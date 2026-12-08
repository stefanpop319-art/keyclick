import AVFoundation
import CoreGraphics

/// The real shape of each pack's click, for the cards: peak per segment, sqrt-normalised.
/// Same recipe as the web studio's waveformBars(). Its own AVAudioFile read, read-only;
/// SoundEngine and its buffers are never touched.
enum PackSignature {
    static let barCount = 18

    /// One sample file per pack: 10ff uses keys/a.mp3, the others packs/<id>/1.wav.
    static func load(soundsDirectory dir: URL) -> [String: [CGFloat]] {
        var result: [String: [CGFloat]] = [:]
        for pack in availablePacks {
            let file = pack.id == "10ff"
                ? dir.appendingPathComponent("keys/a.mp3")
                : dir.appendingPathComponent("packs/\(pack.id)/1.wav")
            if let bars = bars(of: file) {
                result[pack.id] = bars
            }
        }
        return result
    }

    static func bars(of url: URL, count: Int = barCount) -> [CGFloat]? {
        guard let file = try? AVAudioFile(forReading: url),
              file.length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil,
              let channel = buffer.floatChannelData?[0]
        else { return nil }
        return bars(of: UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)), count: count)
    }

    static func bars<C: Collection>(of samples: C, count: Int) -> [CGFloat] where C.Element == Float, C.Index == Int {
        guard count > 0, !samples.isEmpty else { return [] }
        let step = max(1, samples.count / count)
        let peaks: [Float] = (0..<count).map { bar in
            let start = min(samples.count, bar * step)
            let end = min(samples.count, start + step)
            return samples[start..<end].reduce(0) { max($0, abs($1)) }
        }
        let top = max(peaks.max() ?? 0, 0.0001)
        return peaks.map { CGFloat(($0 / top).squareRoot()) }
    }
}
