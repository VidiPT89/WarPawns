import AVFoundation
import UIKit

enum Cue: Hashable {
    case cord, launch, clash, ringOut, victory, tap, perfect, smash
    case beast(Beast)
}

/// Synthesised sound on its own queue, never on the main one. No audio files.
final class SoundBoard {
    private let queue = DispatchQueue(label: "dev.ividi.WarPawns.sound", qos: .userInitiated)
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var next = 0
    private var ready = false
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private let volume: Float = 0.55

    init() {
        queue.async { [weak self] in self?.prepare() }
    }

    private func prepare() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        for _ in 0..<6 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players.append(node)
        }
        engine.mainMixerNode.outputVolume = volume
        buffers[.cord] = render(0.32) { t, n in Self.noise(&n) * 0.5 * Self.env(t, 0.005, 0.32) + sin(2 * .pi * (900 - 1500 * t) * t) * 0.2 * Self.env(t, 0.005, 0.3) }
        buffers[.launch] = renderWhoosh()
        buffers[.clash] = render(0.09) { t, n in
            (sin(2 * .pi * 2900 * t) * 0.5 + sin(2 * .pi * 4700 * t) * 0.3 + Self.noise(&n) * 0.4) * exp(-t * 55)
        }
        buffers[.tap] = render(0.05) { t, _ in sin(2 * .pi * 1400 * t) * 0.35 * exp(-t * 80) }
        buffers[.ringOut] = render(0.7) { t, _ in
            (sin(2 * .pi * 98 * t) * 0.7 + sin(2 * .pi * 147 * t) * 0.25) * Self.env(t, 0.01, 0.7)
        }
        buffers[.perfect] = renderNotes([1046.5, 1568.0], each: 0.07, tail: 0.35)
        buffers[.smash] = render(0.32) { t, n in
            (sin(2 * .pi * (140 - 80 * t) * t) * 0.9 * exp(-t * 11) + Self.noise(&n) * 0.55 * exp(-t * 28))
        }
        buffers[.victory] = renderNotes([523.25, 659.25, 783.99], each: 0.16, tail: 0.5)
        for beast in Beast.allCases {
            let base = Self.baseFrequency(beast)
            buffers[.beast(beast)] = renderNotes([base, base * 1.5], each: 0.14, tail: 0.45)
        }
        do {
            try engine.start()
            players.forEach { $0.play() }
            ready = true
        } catch {
            ready = false
        }
    }

    func play(_ cue: Cue) {
        queue.async { [weak self] in
            guard let self, self.ready, let buffer = self.buffers[cue] else { return }
            if !self.engine.isRunning {
                try? self.engine.start()
                self.players.forEach { $0.play() }
            }
            let node = self.players[self.next % self.players.count]
            self.next += 1
            node.scheduleBuffer(buffer, at: nil, options: [])
            if !node.isPlaying { node.play() }
        }
    }

    // MARK: Synthesis

    private static func baseFrequency(_ beast: Beast) -> Double {
        // Each beast sings from its own note, from a warm A3 upward.
        let semitone = Double(Beast.allCases.firstIndex(of: beast) ?? 0) * 2
        return 220 * pow(2, semitone / 12)
    }

    private static func env(_ t: Double, _ attack: Double, _ length: Double) -> Double {
        if t < attack { return t / attack }
        return max(0, 1 - (t - attack) / max(0.001, length - attack))
    }

    private static func noise(_ state: inout UInt32) -> Double {
        state = state &* 1664525 &+ 1013904223
        return Double(state >> 8) / Double(1 << 24) * 2 - 1
    }

    private func render(_ seconds: Double, _ sample: (Double, inout UInt32) -> Double) -> AVAudioPCMBuffer {
        let frames = AVAudioFrameCount(seconds * format.sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let data = buffer.floatChannelData![0]
        var seed: UInt32 = 0x1234_5678
        for i in 0..<Int(frames) {
            let t = Double(i) / format.sampleRate
            data[i] = Float(max(-1, min(1, sample(t, &seed))))
        }
        return buffer
    }

    private func renderWhoosh() -> AVAudioPCMBuffer {
        var low = 0.0
        return render(0.42) { t, n in
            let raw = Self.noise(&n)
            let cutoff = 0.04 + 0.25 * sin(.pi * min(1, t / 0.42))
            low += (raw - low) * cutoff
            return low * 1.6 * sin(.pi * min(1, t / 0.42))
        }
    }

    private func renderNotes(_ notes: [Double], each: Double, tail: Double) -> AVAudioPCMBuffer {
        let total = each * Double(notes.count - 1) + tail
        return render(total) { t, _ in
            var v = 0.0
            for (i, f) in notes.enumerated() {
                let start = Double(i) * each
                guard t >= start else { continue }
                let local = t - start
                let e = Self.env(local, 0.008, tail)
                v += (sin(2 * .pi * f * local) * 0.6 + sin(2 * .pi * f * 2 * local) * 0.18 + sin(2 * .pi * f * 3 * local) * 0.06) * e
            }
            return v * 0.45
        }
    }
}

/// Haptics: light on launch, medium on a clash, heavy on a smash, rigid when the beast leaves, warning on a ring-out.
enum Haptics {
    case launch, clash, smash, beast, ringOut, select

    @MainActor
    func play() {
        switch self {
        case .launch: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .clash: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .smash: UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 1)
        case .beast: UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 1)
        case .ringOut: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .select: UISelectionFeedbackGenerator().selectionChanged()
        }
    }
}
