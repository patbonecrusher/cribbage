import AVFoundation

/// Plays the game's sound effects. They are synthesised when first needed, so the app ships no audio files.
@MainActor
final class SoundPlayer {
    enum Effect: CaseIterable { case card, shuffle, peg, knock, win, lose }

    var enabled = true

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private var next = 0

    init() {
        for _ in 0..<4 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
    }

    func play(_ effect: Effect) {
        guard enabled else { return }
        if !engine.isRunning {
            // Ambient: obeys the silent switch and plays alongside the player's music.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            guard (try? engine.start()) != nil else { return }
        }
        let buffer = buffers[effect] ?? render(effect)
        buffers[effect] = buffer
        let player = players[next]
        next = (next + 1) % players.count
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    private func render(_ effect: Effect) -> AVAudioPCMBuffer {
        var seed: UInt32 = 12345
        func noise() -> Double {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Double(seed >> 8) / Double(1 << 23) - 1
        }
        /// A short knock of wood starting at `start`.
        func clack(_ t: Double, start: Double, pitch: Double, ring: Double, gain: Double) -> Double {
            let u = t - start
            guard u >= 0 else { return 0 }
            let tone = sin(2 * .pi * pitch * u) * 0.6 + sin(2 * .pi * pitch * 2.31 * u) * 0.3
            return gain * (tone * exp(-u / ring) + noise() * 0.5 * exp(-u / 0.004))
        }
        /// The snap and hiss of a card sliding off the pack.
        func flick(_ t: Double, start: Double, gain: Double) -> Double {
            let u = t - start
            guard u >= 0 else { return 0 }
            return gain * (noise() * (exp(-u / 0.018) * 0.5 + exp(-u / 0.003) * 0.5) + sin(2 * .pi * 240 * u) * exp(-u / 0.012) * 0.4)
        }
        /// A soft bell note.
        func note(_ t: Double, start: Double, pitch: Double) -> Double {
            let u = t - start
            guard u >= 0 else { return 0 }
            return (sin(2 * .pi * pitch * u) + 0.3 * sin(4 * .pi * pitch * u)) * exp(-u / 0.28) * min(u / 0.005, 1) * 0.3
        }

        let duration: Double
        let sample: (Double) -> Double
        switch effect {
        case .card: duration = 0.12; sample = { flick($0, start: 0, gain: 0.55) }
        case .shuffle:
            duration = 0.55
            sample = { t in (0..<14).reduce(0) { $0 + flick(t, start: Double($1) * 0.032, gain: 0.3) } }
        case .peg:
            // A peg pushed into its hole: a small bright tick.
            duration = 0.14
            sample = { clack($0, start: 0, pitch: 1150, ring: 0.012, gain: 0.6) + clack($0, start: 0.02, pitch: 520, ring: 0.02, gain: 0.3) }
        case .knock:
            // Knuckles on the table for a go.
            duration = 0.32
            sample = { clack($0, start: 0, pitch: 190, ring: 0.04, gain: 0.9) + clack($0, start: 0.13, pitch: 170, ring: 0.04, gain: 0.7) }
        case .win:
            duration = 1.2
            sample = { t in zip([0, 0.12, 0.24, 0.36], [523.25, 659.25, 783.99, 1046.5]).reduce(0) { $0 + note(t, start: $1.0, pitch: $1.1) } }
        case .lose:
            duration = 1.0
            sample = { t in zip([0, 0.18, 0.36], [392.0, 329.63, 261.63]).reduce(0) { $0 + note(t, start: $1.0, pitch: $1.1) } }
        }

        let frames = AVAudioFrameCount(duration * format.sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let samples = buffer.floatChannelData![0]
        for i in 0..<Int(frames) {
            let t = Double(i) / format.sampleRate
            let fadeOut = min((duration - t) / 0.01, 1)
            samples[i] = Float(max(-1, min(1, sample(t))) * fadeOut)
        }
        return buffer
    }
}
