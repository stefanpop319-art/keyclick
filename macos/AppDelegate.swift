import Cocoa
import Combine
import SwiftUI

// MARK: - Menu Bar Controller & Global Event Tap

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var soundEngine: SoundEngine!
    private var model: AppModel!
    private var panel: StatusPanel!
    private var hosting: NSHostingController<PanelView>!
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var outsideClickMonitor: Any?
    private var lastPanelClose = Date.distantPast
    private var cancellables = Set<AnyCancellable>()
    private let uiTest: UITest.Mode?

    init(uiTest: UITest.Mode? = nil) {
        self.uiTest = uiTest
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // UI test mode never reads or writes the live app's settings.
        let defaults = uiTest == nil ? UserDefaults.standard : UITest.defaults

        let soundsDir = resolveSoundsDirectory()
        soundEngine = SoundEngine(soundsDirectory: soundsDir)

        if let savedPack = defaults.string(forKey: "activePackId"),
           availablePacks.contains(where: { $0.id == savedPack }) {
            soundEngine.activePackId = savedPack
        } else {
            soundEngine.activePackId = "10ff"
        }

        if defaults.object(forKey: "volume") != nil {
            soundEngine.volume = min(max(defaults.float(forKey: "volume"), 0), 1)
        }
        if uiTest != nil {
            soundEngine.volume = UITest.startVolume
        }

        // Starts false: only a created event tap makes the panel say keys are heard.
        model = AppModel(
            engine: soundEngine,
            defaults: defaults,
            isTrusted: false,
            signatures: PackSignature.load(soundsDirectory: soundsDir),
            canManageLoginItem: uiTest == nil
        )
        setupStatusItem()
        setupPanel()
        if let uiTest {
            // No event tap: nothing doubles the live app's sounds and no permission prompt appears.
            // The panel honestly shows that keys are not heard.
            UITest.run(uiTest, delegate: self, model: model)
        } else {
            setupEventTap()
        }
    }

    private func resolveSoundsDirectory() -> URL {
        if let resourceURL = Bundle.main.resourceURL {
            let bundled = resourceURL.appendingPathComponent("sounds")
            if FileManager.default.fileExists(atPath: bundled.path) {
                return bundled
            }
        }
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        return cwd.appendingPathComponent("sounds")
    }

    // MARK: Status item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
            button.setAccessibilityTitle("KeyClick")
        }
        model.$isEnabled
            .sink { [weak self] isOn in self?.updateStatusIcon(isOn: isOn) }
            .store(in: &cancellables)
    }

    private func updateStatusIcon(isOn: Bool) {
        guard let button = statusItem.button else { return }
        button.image = StatusIcon.image(isOn: isOn)
        button.alphaValue = isOn ? 1.0 : 0.5
    }

    @objc private func statusItemClicked() {
        if NSApp.currentEvent?.type == .rightMouseDown {
            showFallbackMenu()
        } else if panel.isVisible {
            closePanel()
        } else if Date().timeIntervalSince(lastPanelClose) > 0.2 {
            // The guard stops a click that just closed the panel (focus loss) from reopening it.
            openPanel()
        }
    }

    private func showFallbackMenu() {
        closePanel()
        let menu = NSMenu()
        let open = NSMenuItem(title: "Deschide", action: #selector(openPanelFromMenu), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Închide KeyClick", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func openPanelFromMenu() {
        openPanel()
    }

    // MARK: Panel

    private func setupPanel() {
        let root = PanelView(
            model: model,
            version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "",
            openAccessibility: { [weak self] in self?.openAccessibilitySettings() },
            quit: { NSApp.terminate(nil) }
        )
        hosting = NSHostingController(rootView: root)
        hosting.sizingOptions = []  // the panel frame is set by fitPanel(), not by SwiftUI
        panel = StatusPanel(content: hosting.view)
        panel.onClose = { [weak self] in self?.closePanel() }
        // Rows that change the panel's height: re-fit (and re-clamp) while it is open.
        Publishers.Merge3(
            model.$isTrusted.map { _ in () },
            model.$loginMessage.map { _ in () },
            model.$loginNeedsApproval.map { _ in () }
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] in
            guard let self, self.panel.isVisible else { return }
            self.fitPanel()
        }
        .store(in: &cancellables)
        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.closePanel() }
        }
    }

    /// Sizes the panel to its content under the status item, never taller than the screen allows
    /// (PanelView switches to a scroll view when it gets less than its natural height).
    func fitPanel() {
        guard let button = statusItem.button, let buttonWindow = button.window else { return }
        let ideal = hosting.sizeThatFits(in: CGSize(width: PanelView.width, height: .greatestFiniteMagnitude))
        let anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame ?? anchor
        let top = min(anchor.minY - 6, screen.maxY)
        let height = min(ideal.height, screen.height - 16, top - screen.minY - 8)
        let width = PanelView.width
        let x = min(max(anchor.midX - width / 2, screen.minX + 8), screen.maxX - width - 8)
        panel.setFrame(NSRect(x: x, y: top - height, width: width, height: height), display: true)
        panel.invalidateShadow()
    }

    func openPanel() {
        guard !panel.isVisible else { return }
        model.panelDidOpen(isTrusted: isTapLive)
        fitPanel()

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.alphaValue = reduceMotion ? 1 : 0
        panel.makeKeyAndOrderFront(nil)
        if !reduceMotion {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
                panel.animator().alphaValue = 1
            }
        }

        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
        }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.closePanel() }
        }
    }

    func closePanel() {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        lastPanelClose = Date()
        model.panelDidClose()
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// One line for `--ui-test`: where the panel and the status button actually are.
    func uiTestReport(_ label: String) -> String {
        let screen = (statusItem.button?.window?.screen ?? NSScreen.main)?.visibleFrame ?? .zero
        var button = NSRect.zero
        if let b = statusItem.button, let w = b.window {
            button = w.convertToScreen(b.convert(b.bounds, to: nil))
        }
        return "UITEST \(label) window=\(panel.windowNumber) frame=\(NSStringFromRect(panel.frame))"
            + " screen.visible=\(NSStringFromRect(screen)) statusButton=\(NSStringFromRect(button))"
            + " isVisible=\(panel.isVisible)"
    }

    // MARK: Event tap

    /// Keys are heard only if the tap exists and is enabled; AX trust alone is not enough.
    private var isTapLive: Bool {
        eventTap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false
    }

    private func setupEventTap() {
        _ = AXIsProcessTrustedWithOptions([
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary)

        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon = refcon else { return Unmanaged.passUnretained(event) }
                let delegate = Unmanaged<AppDelegate>.fromOpaque(refcon).takeUnretainedValue()
                delegate.handleEvent(type: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) else {
            model.isTrusted = false
            Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] timer in
                guard let self = self else { timer.invalidate(); return }
                if AXIsProcessTrusted() {
                    timer.invalidate()
                    self.setupEventTap()
                }
            }
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        model.isTrusted = true
    }

    private func handleEvent(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return
        }

        guard model.isEnabled else { return }

        if type == .leftMouseDown || type == .rightMouseDown {
            if model.playOnMouseClick {
                DispatchQueue.main.async { [weak self] in
                    self?.soundEngine.play(key: "space")
                }
            }
            return
        }

        if type == .keyDown {
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
                return
            }

            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            let keyName: String

            if keyCode == 51 || keyCode == 117 {
                keyName = "backspace"
            } else if keyCode == 49 || keyCode == 36 || keyCode == 76 {
                keyName = "space"
            } else {
                var length = 0
                var chars = [UniChar](repeating: 0, count: 4)
                event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &length, unicodeString: &chars)
                if length > 0, let scalar = UnicodeScalar(chars[0]) {
                    let ch = String(scalar).lowercased()
                    keyName = (ch >= "a" && ch <= "z") ? ch : "space"
                } else {
                    keyName = "space"
                }
            }

            DispatchQueue.main.async { [weak self] in
                self?.soundEngine.play(key: keyName)
                self?.model.keystrokeDidPlay()  // UI pulse only, after the sound is scheduled
            }
        }
    }
}

// MARK: - Panel window

/// Borderless panel under the status item. Esc closes, ⌘Q quits (there is no main menu).
final class StatusPanel: NSPanel {
    var onClose: (() -> Void)?

    init(content: NSView) {
        super.init(
            contentRect: NSRect(origin: .zero, size: content.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        contentView = content
    }

    override var canBecomeKey: Bool { true }

    // Typing while the panel is key must not add the system alert beep on top of the click.
    override func noResponder(for eventSelector: Selector) {
        if eventSelector == #selector(NSResponder.keyDown(with:)) { return }
        super.noResponder(for: eventSelector)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if event.keyCode == 53 {  // Esc
                onClose?()
                return
            }
            if flags == .command, event.charactersIgnoringModifiers == "q" {
                NSApp.terminate(nil)
                return
            }
        }
        super.sendEvent(event)
    }
}

// MARK: - Status icon

/// Template keycap glyph: lit top face when on, outline only when off.
enum StatusIcon {
    static func image(isOn: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let cap = NSBezierPath(roundedRect: NSRect(x: 2, y: 2.5, width: 14, height: 13), xRadius: 3.5, yRadius: 3.5)
            cap.lineWidth = 1.4
            cap.stroke()
            let face = NSBezierPath(roundedRect: NSRect(x: 4.6, y: 7.0, width: 8.8, height: 6.6), xRadius: 1.8, yRadius: 1.8)
            if isOn {
                face.fill()
            } else {
                face.lineWidth = 1.1
                face.stroke()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = isOn ? "KeyClick pornit" : "KeyClick oprit"
        return image
    }
}
