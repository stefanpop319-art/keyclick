import Cocoa
import SwiftUI

/// `--snapshot <dir>`: renders the panel offscreen at 2x and exits.
/// Fixture state only: no SoundEngine, no event tap, no AX prompt, no status item, no defaults writes.
enum Snapshot {
    @MainActor
    static func run(to dir: URL) -> Int32 {
        selfCheck()
        NSApplication.shared.setActivationPolicy(.prohibited)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            FileHandle.standardError.write("snapshot: cannot create \(dir.path): \(error)\n".data(using: .utf8)!)
            return 1
        }

        // Read-only: measures the bundled samples, like the live app does at launch.
        let soundsDir = (Bundle.main.resourceURL ?? URL(fileURLWithPath: ".")).appendingPathComponent("sounds")
        let signatures = PackSignature.load(soundsDirectory: soundsDir)
        guard signatures.count == availablePacks.count else {
            FileHandle.standardError.write("snapshot: measured \(signatures.count)/\(availablePacks.count) pack signatures in \(soundsDir.path)\n".data(using: .utf8)!)
            return 1
        }

        let shots: [(file: String, scheme: ColorScheme, trusted: Bool)] = [
            ("panel-dark.png", .dark, true),
            ("panel-light.png", .light, true),
            ("panel-dark-no-permission.png", .dark, false),
        ]
        for shot in shots {
            let view = PanelView(
                model: AppModel(fixtureTrusted: shot.trusted, signatures: signatures),
                version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev",
                openAccessibility: {},
                quit: {}
            )
            .environment(\.colorScheme, shot.scheme)
            // A little backdrop so the rounded corners and hairline read in the PNG.
            .padding(24)
            .background(shot.scheme == .dark ? Color(white: 0.30) : Color(white: 0.82))

            let url = dir.appendingPathComponent(shot.file)
            guard let rep = render(view, dark: shot.scheme == .dark),
                  let png = rep.representation(using: .png, properties: [:]) else {
                FileHandle.standardError.write("snapshot: render failed for \(shot.file)\n".data(using: .utf8)!)
                return 1
            }
            let colours = distinctColours(rep)
            guard colours > 50 else {
                FileHandle.standardError.write("snapshot: \(shot.file) looks blank (\(colours) colours)\n".data(using: .utf8)!)
                return 1
            }
            do {
                try png.write(to: url)
            } catch {
                FileHandle.standardError.write("snapshot: cannot write \(url.path): \(error)\n".data(using: .utf8)!)
                return 1
            }
            print("wrote \(url.path) \(rep.pixelsWide)x\(rep.pixelsHigh), \(colours) colours")
        }
        return 0
    }

    /// SwiftUI's own renderer: every control in the panel is drawn in SwiftUI, and unlike
    /// `cacheDisplay` it keeps shadow direction right (cacheDisplay drew them flipped, above surfaces).
    @MainActor
    private static func render<V: View>(_ view: V, dark: Bool) -> NSBitmapImageRep? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        var image: CGImage?
        NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
            image = renderer.cgImage
        }
        return image.map { NSBitmapImageRep(cgImage: $0) }
    }

    private static func distinctColours(_ rep: NSBitmapImageRep) -> Int {
        var seen = Set<UInt32>()
        for y in stride(from: 0, to: rep.pixelsHigh, by: 3) {
            for x in stride(from: 0, to: rep.pixelsWide, by: 3) {
                var px = [Int](repeating: 0, count: 4)
                rep.getPixel(&px, atX: x, y: y)
                seen.insert(UInt32(px[0]) << 24 | UInt32(px[1]) << 16 | UInt32(px[2]) << 8 | UInt32(px[3]))
            }
        }
        return seen.count
    }

    /// Self-check for the new non-trivial logic (runs on every snapshot, survives -O).
    private static func selfCheck() {
        precondition(snappedVolume(0.34) == 0.35, "snaps to 35")
        precondition(snappedVolume(0.59) == 0.60, "snaps to 60")
        precondition(snappedVolume(0.50) == 0.50, "free between ticks")
        precondition(snappedVolume(-0.2) == 0, "clamps low")
        precondition(snappedVolume(1.3) == 1, "clamps high")
        let pack = SoundPack(id: "x", title: "NK Creams (Thocky)")
        precondition(pack.name == "NK Creams" && pack.character == "Thocky", "pack title split")
        let bars = PackSignature.bars(of: [0, -1, 0.1, 0.25] as [Float], count: 2)
        precondition(bars == [1, 0.5], "peak per segment, sqrt-normalised")
        precondition(PackSignature.bars(of: [] as [Float], count: 18).isEmpty, "empty file, no bars")
        precondition(availablePacks.allSatisfy { !$0.name.isEmpty && !$0.character.isEmpty }, "all packs split")
    }
}
