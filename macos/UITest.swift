import Cocoa

/// `--ui-test` and `--ui-test-cycle`: drive the real status item and panel so they can be checked at
/// runtime next to the live app. No event tap, no AX prompt, no SMAppService, own defaults suite.
enum UITest {
    enum Mode { case panel, cycle }

    static let defaults = UserDefaults(suiteName: "com.stefan.keyclick10ff.uitest") ?? UserDefaults()
    static let startVolume: Float = 0.2

    private static let openDelay = 0.5
    private static let stepGap = 0.3
    private static let quitAfter = 6.0

    static func run(_ mode: Mode, delegate: AppDelegate, model: AppModel) {
        after(openDelay) {
            delegate.openPanel()
            emit(delegate.uiTestReport("panel"))
            if mode == .cycle {
                runCycle(delegate: delegate, model: model)
            }
        }
    }

    private static func runCycle(delegate: AppDelegate, model: AppModel) {
        // Same model calls the UI uses: the slider sets `volume` then commits on release.
        var steps: [(name: String, action: () -> Void)] = [
            ("close", { delegate.closePanel() }),
            ("reopen", { delegate.openPanel() }),
            ("volume-0.6", { model.volume = snappedVolume(0.6); model.commitVolume() }),
            ("volume-0.35", { model.volume = snappedVolume(0.35); model.commitVolume() }),
        ]
        steps += availablePacks.map { pack in ("pack-\(pack.id)", { model.selectPack(pack.id) }) }
        steps += [
            ("appearance-aqua", { NSApp.appearance = NSAppearance(named: .aqua); delegate.fitPanel() }),
            ("appearance-darkAqua", { NSApp.appearance = NSAppearance(named: .darkAqua); delegate.fitPanel() }),
        ]
        for (index, step) in steps.enumerated() {
            after(stepGap * Double(index + 1)) {
                step.action()
                emit(delegate.uiTestReport("step=\(step.name)"))
            }
        }
        after(quitAfter - openDelay) {
            emit("UITEST done")
            NSApp.terminate(nil)
        }
    }

    private static func after(_ seconds: Double, _ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// Unbuffered, so lines arrive even when stdout is a pipe.
    private static func emit(_ line: String) {
        FileHandle.standardOutput.write((line + "\n").data(using: .utf8)!)
    }
}
