import Observation
import SwiftUI
import UIKit

enum Appearance: String, CaseIterable, Identifiable {
    case dark, light, system

    var id: String { rawValue }

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return .unspecified
        }
    }
}

/// The interface model: preferences and progress, read from and written to UserDefaults.
@Observable
final class AppModel {
    private enum Key {
        static let language = "language"
        static let appearance = "appearance"
        static let sound = "sound"
        static let haptics = "haptics"
        static let save = "save"
        static let sensitivity = "sensitivity"
        static let aimGuide = "aimGuide"
        static let launchButton = "launchButton"
        static let leftHanded = "leftHanded"
        static let music = "music"
        static let musicLevel = "musicLevel"
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored let sounds = SoundBoard()

    var lang: Lang { didSet { defaults.set(lang.rawValue, forKey: Key.language) } }
    var appearance: Appearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: Key.appearance)
            applyAppearance()
        }
    }
    var soundOn: Bool { didSet { defaults.set(soundOn, forKey: Key.sound) } }
    var hapticsOn: Bool { didSet { defaults.set(hapticsOn, forKey: Key.haptics) } }
    /// Background music, apart from the sound effects.
    var musicOn: Bool {
        didSet {
            defaults.set(musicOn, forKey: Key.music)
            sounds.playMusic(musicOn ? theme : nil)
        }
    }
    /// Music level from 0 to 1, set in Settings.
    var musicLevel: Double {
        didSet {
            defaults.set(musicLevel, forKey: Key.musicLevel)
            sounds.setMusicLevel(musicLevel)
        }
    }
    /// The theme the current screen asks for, kept so the music can come back when switched on.
    @ObservationIgnored private var theme: MusicTheme?
    var progress: Progress { didSet { defaults.set(progress.encoded(), forKey: Key.save) } }
    /// Scales the steering finger, from gentle to full.
    var sensitivity: Double { didSet { defaults.set(sensitivity, forKey: Key.sensitivity) } }
    /// Shows the launch line while pulling the cord.
    var aimGuide: Bool { didSet { defaults.set(aimGuide, forKey: Key.aimGuide) } }
    /// A button that launches at a good power, for anyone who cannot pull the cord.
    var launchButton: Bool { didSet { defaults.set(launchButton, forKey: Key.launchButton) } }
    /// Puts the action buttons in mirror order.
    var leftHanded: Bool { didSet { defaults.set(leftHanded, forKey: Key.leftHanded) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let stored = defaults.string(forKey: Key.language), let lang = Lang(rawValue: stored) {
            self.lang = lang
        } else {
            let initial = Lang.initial(preferred: Locale.preferredLanguages)
            self.lang = initial
            defaults.set(initial.rawValue, forKey: Key.language)
        }
        appearance = Appearance(rawValue: defaults.string(forKey: Key.appearance) ?? "") ?? .system
        soundOn = defaults.object(forKey: Key.sound) as? Bool ?? true
        hapticsOn = defaults.object(forKey: Key.haptics) as? Bool ?? true
        musicOn = defaults.object(forKey: Key.music) as? Bool ?? true
        musicLevel = defaults.object(forKey: Key.musicLevel) as? Double ?? 0.7
        progress = Progress.decode(defaults.data(forKey: Key.save))
        sensitivity = min(1, max(0.4, defaults.object(forKey: Key.sensitivity) as? Double ?? 1))
        aimGuide = defaults.object(forKey: Key.aimGuide) as? Bool ?? true
        launchButton = defaults.bool(forKey: Key.launchButton)
        leftHanded = defaults.bool(forKey: Key.leftHanded)
        sounds.setMusicLevel(musicLevel)
    }

    func t(_ key: String) -> String { Copy.text(key, lang) }

    var selectedBuild: PawnBuild { progress.build(for: progress.selected) }

    /// Forces the chosen appearance on every window, sheets included.
    func applyAppearance() {
        let style = appearance.interfaceStyle
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }

    // MARK: Feedback

    func play(_ cue: Cue) {
        guard soundOn else { return }
        sounds.play(cue)
    }

    /// Asks for a theme. It plays only while music is on.
    func music(_ theme: MusicTheme) {
        self.theme = theme
        if musicOn { sounds.playMusic(theme) }
    }

    @MainActor
    func buzz(_ haptic: Haptics) {
        guard hapticsOn else { return }
        haptic.play()
    }

    // MARK: Progress

    func resetProgress() {
        progress.reset()
    }

    func open(_ url: String) {
        guard let url = URL(string: url) else { return }
        UIApplication.shared.open(url)
    }
}
