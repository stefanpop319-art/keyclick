import Cocoa
import AVFoundation

// MARK: - Sound Pack Definition

struct SoundPack {
    let id: String
    let title: String
}

let availablePacks: [SoundPack] = [
    SoundPack(id: "10ff", title: "10FastFingers (Default)"),
    SoundPack(id: "nk-creams", title: "NK Creams (Thocky)"),
    SoundPack(id: "akko-lavenders", title: "Akko Lavenders (Tactil)"),
    SoundPack(id: "tealios-v2", title: "Tealios V2 (Linear)"),
    SoundPack(id: "cherrymx-blue-pbt", title: "Cherry MX Blue (Clicky)"),
    SoundPack(id: "typewriter", title: "Typewriter (Retro)")
]

// MARK: - Zero-Latency Audio Engine

final class SoundEngine {
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayerIndex = 0
    private var keyBuffers10FF: [String: AVAudioPCMBuffer] = [:]
    private var packBuffers: [String: [AVAudioPCMBuffer]] = [:]
    private var lastRandomIndex: Int = -1
    private let mixerFormat: AVAudioFormat

    var activePackId: String = "10ff"
    var volume: Float = 0.35 {
        didSet {
            engine.mainMixerNode.outputVolume = volume
        }
    }

    init(soundsDirectory: URL) {
        mixerFormat = engine.mainMixerNode.outputFormat(forBus: 0)

        for _ in 0..<16 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: mixerFormat)
            players.append(node)
        }

        engine.mainMixerNode.outputVolume = volume
        try? engine.start()

        preload10FF(from: soundsDirectory)
        preloadPacks(from: soundsDirectory)
    }

    private func preload10FF(from dir: URL) {
        let keysDir = dir.appendingPathComponent("keys")
        let names = Array("abcdefghijklmnopqrstuvwxyz").map(String.init) + ["space", "backspace"]

        for name in names {
            let fileURL = keysDir.appendingPathComponent("\(name).mp3")
            if let buffer = loadBuffer(url: fileURL) {
                keyBuffers10FF[name] = buffer
            }
        }
    }

    private func preloadPacks(from dir: URL) {
        let packsDir = dir.appendingPathComponent("packs")
        for pack in availablePacks where pack.id != "10ff" {
            let packDir = packsDir.appendingPathComponent(pack.id)
            guard let files = try? FileManager.default.contentsOfDirectory(
                at: packDir,
                includingPropertiesForKeys: nil
            ) else { continue }

            let sorted = files
                .filter { $0.pathExtension.lowercased() == "wav" || $0.pathExtension.lowercased() == "mp3" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }

            var loaded: [AVAudioPCMBuffer] = []
            for fileURL in sorted {
                if let buf = loadBuffer(url: fileURL) {
                    loaded.append(buf)
                }
            }
            if !loaded.isEmpty {
                packBuffers[pack.id] = loaded
            }
        }
    }

    private func loadBuffer(url: URL) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let frameCount = AVAudioFrameCount(file.length)
        guard let srcBuffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount) else {
            return nil
        }
        do {
            try file.read(into: srcBuffer)
        } catch {
            return nil
        }

        if file.processingFormat == mixerFormat {
            return srcBuffer
        }

        guard let converter = AVAudioConverter(from: file.processingFormat, to: mixerFormat) else {
            return nil
        }
        let ratio = mixerFormat.sampleRate / file.processingFormat.sampleRate
        let dstCapacity = AVAudioFrameCount(Double(frameCount) * ratio) + 64
        guard let dstBuffer = AVAudioPCMBuffer(pcmFormat: mixerFormat, frameCapacity: dstCapacity) else {
            return nil
        }

        var error: NSError?
        var consumed = false
        converter.convert(to: dstBuffer, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .endOfStream
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return srcBuffer
        }

        return error == nil ? dstBuffer : nil
    }

    func play(key: String) {
        let buffer: AVAudioPCMBuffer?
        if activePackId == "10ff" {
            let normalized = keyBuffers10FF[key] != nil ? key : "space"
            buffer = keyBuffers10FF[normalized]
        } else if let samples = packBuffers[activePackId], !samples.isEmpty {
            var idx = Int.random(in: 0..<samples.count)
            if samples.count > 1 && idx == lastRandomIndex {
                idx = (idx + 1) % samples.count
            }
            lastRandomIndex = idx
            buffer = samples[idx]
        } else {
            buffer = keyBuffers10FF["space"]
        }

        guard let playBuffer = buffer else { return }

        if !engine.isRunning {
            try? engine.start()
        }

        let player = players[nextPlayerIndex]
        nextPlayerIndex = (nextPlayerIndex + 1) % players.count

        player.stop()
        player.scheduleBuffer(playBuffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }
}
