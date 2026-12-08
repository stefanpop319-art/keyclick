import AppKit
import Combine
import ServiceManagement
import SwiftUI

// Volume presets from the old menu; the slider snaps to them when close.
let volumeTicks: [Float] = [0.20, 0.35, 0.60, 1.00]

func snappedVolume(_ value: Float, radius: Float = 0.025) -> Float {
    let clamped = min(max(value, 0), 1)
    return volumeTicks.first(where: { abs($0 - clamped) <= radius }) ?? clamped
}

extension SoundPack {
    /// "NK Creams (Thocky)" -> "NK Creams" / "Thocky"
    var name: String { title.components(separatedBy: " (").first ?? title }
    var character: String {
        guard let open = title.firstIndex(of: "("), let close = title.lastIndex(of: ")") else { return "" }
        return String(title[title.index(after: open)..<close])
    }
}

/// Keystroke pulse for the live indicator, kept out of AppModel so a keystroke only
/// redraws the views that observe it (the selected card), never the whole panel.
final class KeyPulse: ObservableObject {
    /// 0...1: jumps to 1 per keystroke, then decays.
    @Published private(set) var level: CGFloat = 0
    private var generation = 0

    func hit() {
        generation &+= 1
        let current = generation
        level = 1
        // A couple of frames later, so the peak renders; a newer key cancels this decay.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
            guard let self, self.generation == current else { return }
            withAnimation(.easeOut(duration: 0.32)) { self.level = 0 }
        }
    }
}

/// UI state for the panel. Settings keys and meanings are the ones v1 used.
/// With `defaults == nil` (snapshot mode) it never touches settings, audio or the system.
final class AppModel: ObservableObject {
    private let defaults: UserDefaults?
    private let engine: SoundEngine?

    @Published var isEnabled: Bool {
        didSet { defaults?.set(isEnabled, forKey: "isEnabled") }
    }
    @Published var playOnMouseClick: Bool {
        didSet { defaults?.set(playOnMouseClick, forKey: "playOnMouseClick") }
    }
    @Published private(set) var activePackId: String
    /// Live while dragging; saved and previewed by `commitVolume()`.
    @Published var volume: Float {
        didSet { engine?.volume = volume }
    }
    @Published var isTrusted: Bool
    @Published private(set) var launchAtLogin = false
    @Published private(set) var loginMessage: String?
    @Published private(set) var loginNeedsApproval = false
    let pulse = KeyPulse()
    /// Measured waveform bars per pack id (see PackSignature), read once at launch.
    let signatures: [String: [CGFloat]]
    // Plain stored flag: the hot path must not publish anything while the panel is hidden.
    private var isPanelVisible = false

    /// False in `--ui-test`: SMAppService is never called and the login toggle is disabled.
    let canManageLoginItem: Bool

    init(
        engine: SoundEngine, defaults: UserDefaults, isTrusted: Bool,
        signatures: [String: [CGFloat]], canManageLoginItem: Bool = true
    ) {
        self.engine = engine
        self.defaults = defaults
        self.signatures = signatures
        self.canManageLoginItem = canManageLoginItem
        isEnabled = defaults.object(forKey: "isEnabled") != nil ? defaults.bool(forKey: "isEnabled") : true
        playOnMouseClick = defaults.object(forKey: "playOnMouseClick") != nil
            ? defaults.bool(forKey: "playOnMouseClick") : false
        activePackId = engine.activePackId
        volume = engine.volume
        self.isTrusted = isTrusted
        refreshLoginItem()
    }

    /// Fixture for `--snapshot`: no engine, no defaults, no system calls.
    init(fixtureTrusted: Bool, signatures: [String: [CGFloat]]) {
        engine = nil
        defaults = nil
        self.signatures = signatures
        canManageLoginItem = true  // look of the real app; setLaunchAtLogin still no-ops without defaults
        isEnabled = true
        playOnMouseClick = true
        activePackId = "nk-creams"
        volume = 0.35
        isTrusted = fixtureTrusted
    }

    var activePack: SoundPack? { availablePacks.first { $0.id == activePackId } }
    /// Keys are actually heard: switched on and the event tap is allowed.
    var isLive: Bool { isEnabled && isTrusted }

    // MARK: Actions

    func selectPack(_ id: String) {
        activePackId = id
        engine?.activePackId = id
        defaults?.set(id, forKey: "activePackId")
        engine?.play(key: "a")
    }

    func commitVolume() {
        defaults?.set(volume, forKey: "volume")
        engine?.play(key: "a")
    }

    func testSound() {
        engine?.play(key: "a")
    }

    /// Called after `play` in the event path: one flag check, publishes only while the panel is open.
    func keystrokeDidPlay() {
        guard isPanelVisible else { return }
        pulse.hit()
    }

    func panelDidOpen(isTrusted trusted: Bool) {
        isPanelVisible = true
        isTrusted = trusted
        loginMessage = nil
        refreshLoginItem()
    }

    func panelDidClose() {
        isPanelVisible = false
        // Keeps the level even if a drag never reached onEnded (panel closed mid-drag). No preview.
        defaults?.set(volume, forKey: "volume")
    }

    // MARK: Launch at login (SMAppService, macOS 13+)

    func setLaunchAtLogin(_ on: Bool) {
        guard defaults != nil, canManageLoginItem else { return }
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginMessage = nil
        } catch {
            loginMessage = "Nu s-a putut schimba: \(error.localizedDescription)"
        }
        refreshLoginItem()
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func refreshLoginItem() {
        guard defaults != nil, canManageLoginItem else { return }
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled || status == .requiresApproval
        loginNeedsApproval = status == .requiresApproval
    }
}
