import Foundation

/// Launch options read once at start-up. `-uiTesting` is passed only by the UI test target:
/// it starts from a clean, separate store in English, with no sound and no opening presentation.
enum LaunchOptions {
    static let uiTesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")

    static var defaults: UserDefaults {
        guard uiTesting, let suite = UserDefaults(suiteName: "WarPawns.uiTesting") else { return .standard }
        suite.removePersistentDomain(forName: "WarPawns.uiTesting")
        suite.set("en", forKey: "language")
        suite.set(false, forKey: "sound")
        suite.set(false, forKey: "haptics")
        suite.set(false, forKey: "music")
        return suite
    }
}
