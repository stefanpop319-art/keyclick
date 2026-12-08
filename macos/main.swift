import Cocoa

// Offline render for verification. Checked first so it can never fall through to a live launch.
if let flag = CommandLine.arguments.firstIndex(of: "--snapshot") {
    guard flag + 1 < CommandLine.arguments.count else {
        FileHandle.standardError.write("usage: KeyClick10FF --snapshot <dir>\n".data(using: .utf8)!)
        exit(2)
    }
    let dir = URL(fileURLWithPath: CommandLine.arguments[flag + 1])
    exit(MainActor.assumeIsolated { Snapshot.run(to: dir) })
}

// --ui-test / --ui-test-cycle: real status item and panel for runtime checks, but no event tap,
// no AX prompt, no SMAppService and a separate defaults suite (see UITest.swift).
let uiTest: UITest.Mode? = CommandLine.arguments.contains("--ui-test-cycle") ? .cycle
    : CommandLine.arguments.contains("--ui-test") ? .panel : nil

let app = NSApplication.shared
let delegate = AppDelegate(uiTest: uiTest)
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
