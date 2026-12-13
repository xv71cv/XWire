import Foundation
import AVFoundation

/// Plays an in-memory silent PCM loop with AVAudioSession `.playback` + `.mixWithOthers`
/// so iOS keeps the local DPI proxy alive when switching to Discord or Roblox in Sideload mode.
final class BackgroundKeepAlive {
    private var player: AVAudioPlayer?
    private var active = false

    func start() -> Bool {
        if active { return true }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let wavData = Self.makeSilentWav(seconds: 1, sampleRate: 8000)
            let audioPlayer = try AVAudioPlayer(data: wavData, fileTypeHint: AVFileType.wav.rawValue)
            audioPlayer.numberOfLoops = -1
            audioPlayer.volume = 0.0
            audioPlayer.prepareToPlay()
            let started = audioPlayer.play()
            if started {
                player = audioPlayer
                active = true
            }
            return started
        } catch {
            return false
        }
    }

    func stop() {
        player?.stop()
        player = nil
        active = false
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private static func makeSilentWav(seconds: Int, sampleRate: UInt32) -> Data {
        let numSamples = Int(sampleRate) * max(1, seconds)
        let dataSize = UInt32(numSamples * 2) // 16-bit mono
        let chunkSize = 36 + dataSize

        var data = Data()
        data.append(contentsOf: "RIFF".utf8)
        appendLE(&data, chunkSize)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendLE(&data, UInt32(16))         // PCM subchunk size
        appendLE(&data, UInt16(1))          // AudioFormat = PCM
        appendLE(&data, UInt16(1))          // NumChannels = 1
        appendLE(&data, sampleRate)         // SampleRate
        appendLE(&data, sampleRate * 2)     // ByteRate
        appendLE(&data, UInt16(2))          // BlockAlign
        appendLE(&data, UInt16(16))         // BitsPerSample
        data.append(contentsOf: "data".utf8)
        appendLE(&data, dataSize)
        data.append(Data(count: Int(dataSize)))
        return data
    }

    private static func appendLE<T: FixedWidthInteger>(_ data: inout Data, _ value: T) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
}
