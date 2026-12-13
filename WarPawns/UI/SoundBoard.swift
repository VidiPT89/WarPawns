import AVFoundation
import UIKit

enum Cue: Hashable {
    case cord, launch, clash, ringOut, victory, tap, perfect, smash
    case beast(Beast)
}

/// A looping theme: one for the menus and one per arena. Synthesised, like everything else.
enum MusicTheme: Hashable {
    case menu
    case arena(Arena)

    /// Root note, tempo, a minor or major feel, and how busy the drums are.
    var recipe: (root: Double, bpm: Double, major: Bool, drums: Double, sparkle: Double) {
        switch self {
        case .menu: return (110.00, 96, false, 0.35, 0.5)
        case .arena(let arena):
            switch arena {
            case .training: return (110.00, 100, true, 0.3, 0.4)
            case .emberColiseum: return (73.42, 124, false, 1, 0.5)
            case .glacialRing: return (82.41, 104, false, 0.45, 1)
            case .tempestCircuit: return (98.00, 132, false, 1, 0.6)
            case .ancientGrove: return (87.31, 108, true, 0.6, 0.7)
            case .neonFoundry: return (65.41, 128, false, 1, 0.4)
            case .celestialRift: return (61.74, 96, false, 0.5, 1)
            }
        }
    }
}

/// Synthesised sound on its own queue, never on the main one. No audio files.
final class SoundBoard {
    private let queue = DispatchQueue(label: "dev.ividi.WarPawns.sound", qos: .userInitiated)
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var next = 0
    private var ready = false
    private let musicNode = AVAudioPlayerNode()
    private var themes: [MusicTheme: AVAudioPCMBuffer] = [:]
    private var playingTheme: MusicTheme?
    private var musicFade = 0
    /// The player's music level, 0 to 1, mapped onto the node's range.
    private var musicLevel: Float = 0.7
    private var musicVolume: Float { 0.46 * musicLevel }
    /// Lower while the game is paused.
    private var ducked = false
    private var musicTarget: Float { ducked ? musicVolume * 0.3 : musicVolume }
    /// Themes take about half a second to render, so they are made here and the effects never wait for them.
    private let renderQueue = DispatchQueue(label: "dev.ividi.WarPawns.music", qos: .utility)
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private let volume: Float = 0.55

    init() {
        queue.async { [weak self] in self?.prepare() }
        // iOS stops the engine on an interruption or a route change (headphones in or out): start it again.
        let center = NotificationCenter.default
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in self?.resume() }
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            if type == .ended { self?.resume() }
        }
    }

    /// Restarts the engine if iOS stopped it, and the theme that was playing.
    func resume() {
        queue.async { [weak self] in
            guard let self, !self.buffers.isEmpty else { return }
            if !self.engine.isRunning {
                // Also covers a first start that failed at launch (audio busy): the sounds come back on the next resume.
                try? AVAudioSession.sharedInstance().setActive(true)
                guard (try? self.engine.start()) != nil else { return }
                self.players.forEach { $0.play() }
                self.ready = true
            }
            guard self.ready else { return }
            guard let theme = self.playingTheme, let buffer = self.themes[theme], !self.musicNode.isPlaying else { return }
            self.musicFade += 1
            self.musicNode.volume = 0
            self.musicNode.scheduleBuffer(buffer, at: nil, options: [.loops])
            self.musicNode.play()
            self.ramp(to: self.musicTarget, fade: self.musicFade, steps: 20) {}
        }
    }

    /// Sets the music level from the settings slider (0 to 1), straight away.
    func setMusicLevel(_ level: Double) {
        queue.async { [weak self] in
            guard let self else { return }
            self.musicLevel = Float(min(1, max(0, level)))
            guard self.ready, self.playingTheme != nil, self.musicNode.isPlaying else { return }
            self.musicFade += 1
            self.musicNode.volume = self.musicTarget
        }
    }

    /// Lowers the music (paused) or brings it back.
    func duck(_ on: Bool) {
        queue.async { [weak self] in
            guard let self, self.ready, self.ducked != on else { return }
            self.ducked = on
            guard self.playingTheme != nil, self.musicNode.isPlaying else { return }
            self.musicFade += 1
            self.ramp(to: self.musicTarget, fade: self.musicFade, steps: 8) {}
        }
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
        engine.attach(musicNode)
        engine.connect(musicNode, to: engine.mainMixerNode, format: format)
        musicNode.volume = 0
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

    // MARK: Music

    /// Starts a theme, or stops the music with nil. The same theme again changes nothing.
    func playMusic(_ theme: MusicTheme?) {
        queue.async { [weak self] in
            guard let self, self.ready else { return }
            // A new screen always starts at full level, even if the last one was left while paused.
            if self.ducked {
                self.ducked = false
                if theme == self.playingTheme, theme != nil {
                    self.musicFade += 1
                    self.ramp(to: self.musicTarget, fade: self.musicFade, steps: 8) {}
                }
            }
            guard theme != self.playingTheme else { return }
            self.playingTheme = theme
            self.musicFade += 1
            let fade = self.musicFade
            guard let theme else {
                self.ramp(to: 0, fade: fade) { self.musicNode.stop() }
                return
            }
            if let buffer = self.themes[theme] {
                self.start(buffer, fade: fade)
            } else {
                self.renderQueue.async {
                    let buffer = self.renderTheme(theme)
                    self.queue.async {
                        self.themes[theme] = buffer
                        guard fade == self.musicFade else { return }
                        self.start(buffer, fade: fade)
                    }
                }
            }
        }
    }

    /// Fades the old theme out, then loops the new one and fades it in.
    private func start(_ buffer: AVAudioPCMBuffer, fade: Int) {
        if !engine.isRunning {
            guard (try? engine.start()) != nil else { return }
            players.forEach { $0.play() }
        }
        ramp(to: 0, fade: fade, steps: 6) {
            self.musicNode.stop()
            self.musicNode.scheduleBuffer(buffer, at: nil, options: [.loops])
            self.musicNode.play()
            self.ramp(to: self.musicTarget, fade: fade, steps: 20) {}
        }
    }

    /// Moves the music volume in small steps on the sound queue, then runs `done`.
    private func ramp(to target: Float, fade: Int, steps: Int = 10, done: @escaping () -> Void) {
        let start = musicNode.volume
        guard steps > 0, abs(start - target) > 0.001 else { done(); return }
        func step(_ k: Int) {
            guard fade == musicFade else { return }
            musicNode.volume = start + (target - start) * Float(k) / Float(steps)
            if k >= steps { done(); return }
            queue.asyncAfter(deadline: .now() + 0.03) { step(k + 1) }
        }
        step(1)
    }

    /// Eight bars over a four-chord loop: bass on the eighths, a soft pad, a quiet arpeggio and light drums.
    /// The tail of the last bar is folded back onto the start, so the loop has no seam.
    func renderTheme(_ theme: MusicTheme) -> AVAudioPCMBuffer {
        let recipe = theme.recipe
        let rate = format.sampleRate
        let beat = 60 / recipe.bpm
        let bars = 8
        let length = Int(Double(bars * 4) * beat * rate)
        let tail = Int(1.5 * rate)
        var mix = [Float](repeating: 0, count: length + tail)
        // Semitones above the root for each chord: i–VI–III–VII in minor, I–V–vi–IV in major.
        let chords: [[Double]] = recipe.major ? [[0, 4, 7], [7, 11, 14], [9, 12, 16], [5, 9, 12]] : [[0, 3, 7], [-4, 0, 3], [3, 7, 10], [-2, 2, 5]]
        func freq(_ semis: Double, octave: Double = 0) -> Double { recipe.root * pow(2, (semis + octave * 12) / 12) }
        func add(_ start: Double, _ seconds: Double, _ gain: Double, _ voice: (Double, Double) -> Double) {
            let s0 = Int(start * rate), n = Int(seconds * rate)
            for i in 0..<n where s0 + i < mix.count {
                let t = Double(i) / rate
                mix[s0 + i] += Float(voice(t, seconds) * gain)
            }
        }
        var noise: UInt32 = 0xBEEF
        for bar in 0..<bars {
            let chord = chords[(bar / 2) % chords.count]
            let barStart = Double(bar * 4) * beat
            // Pad: the triad an octave up, slow in, slow out.
            for semis in chord {
                let f = freq(semis, octave: 1)
                add(barStart, beat * 4.2, 0.05) { t, len in
                    let env = min(1, t / 0.6) * max(0, 1 - max(0, t - len + 0.8) / 0.8)
                    return (sin(2 * .pi * f * t) + 0.3 * sin(2 * .pi * f * 2.003 * t)) * env
                }
            }
            for eighth in 0..<8 {
                let t0 = barStart + Double(eighth) * beat / 2
                // Bass: root, with the fifth on the off-beats.
                let bf = freq(chord[0] + (eighth % 4 == 3 ? 7 : 0), octave: 0)
                add(t0, beat * 0.45, 0.16) { t, _ in
                    (sin(2 * .pi * bf * t) + 0.35 * sin(4 * .pi * bf * t)) * exp(-t * 7) * min(1, t / 0.005)
                }
                // Arpeggio: chord tones two octaves up, sixteenth pairs on the busy themes.
                let tone = chord[(eighth + bar) % chord.count]
                let af = freq(tone, octave: 2)
                add(t0, beat * 0.4, 0.035 * recipe.sparkle) { t, _ in
                    let tri = asin(sin(2 * .pi * af * t)) * 2 / .pi
                    return tri * exp(-t * 9) * min(1, t / 0.004)
                }
            }
            guard recipe.drums > 0 else { continue }
            for b in 0..<4 {
                let t0 = barStart + Double(b) * beat
                if b % 2 == 0 || recipe.drums >= 1 && b == 3 {
                    add(t0, 0.25, 0.22 * recipe.drums) { t, _ in sin(2 * .pi * (55 + 90 * exp(-t * 30)) * t) * exp(-t * 14) }
                }
                if b % 2 == 1 {
                    add(t0, 0.18, 0.07 * recipe.drums) { t, _ in Self.noise(&noise) * exp(-t * 22) }
                }
                for half in 0..<2 {
                    add(t0 + Double(half) * beat / 2, 0.05, 0.025 * recipe.drums) { t, _ in Self.noise(&noise) * exp(-t * 90) }
                }
            }
        }
        for i in 0..<tail { mix[i] += mix[length + i] }
        let peak = max(0.001, mix.prefix(length).map { abs($0) }.max() ?? 1)
        let scale = 0.8 / peak
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(length))!
        buffer.frameLength = AVAudioFrameCount(length)
        let data = buffer.floatChannelData![0]
        for i in 0..<length { data[i] = mix[i] * scale }
        return buffer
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
