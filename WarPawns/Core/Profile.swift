import Foundation

/// Achievements with stable ids and real conditions.
enum Achievement: String, CaseIterable, Codable, Identifiable {
    case firstWin, firstSummon, fourBeasts, timedGuard, allArenas, campaign, tournament, dailyStreak, counterStrike

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .firstWin: return "trophy.fill"
        case .firstSummon: return "sparkles"
        case .fourBeasts: return "square.grid.2x2.fill"
        case .timedGuard: return "shield.lefthalf.filled"
        case .allArenas: return "map.fill"
        case .campaign: return "flag.checkered"
        case .tournament: return "crown.fill"
        case .dailyStreak: return "calendar"
        case .counterStrike: return "arrow.uturn.forward.circle.fill"
        }
    }
}

/// A trail colour bought with Spirit Coins. Cosmetic only: it never changes the physics.
enum TrailStyle: String, CaseIterable, Codable, Identifiable {
    case beast, ember, frost, aurora, shadow, gold

    var id: String { rawValue }

    var cost: Int {
        switch self {
        case .beast: return 0
        case .ember, .frost: return 120
        case .aurora: return 200
        case .shadow: return 250
        case .gold: return 300
        }
    }

    /// The colours along the trail; `nil` means the beast's own colour.
    var colors: [UInt32]? {
        switch self {
        case .beast: return nil
        case .ember: return [0xE66A24, 0xFFC04A]
        case .frost: return [0x55C9F0, 0xF6F2EA]
        case .aurora: return [0x6FCF83, 0x55C9F0, 0x9A86F5]
        case .gold: return [0xE4B15A, 0xFFE7B0]
        case .shadow: return [0x2A2240, 0x9A86F5]
        }
    }
}

/// Which mode a match was played in. Training never reaches the profile.
enum PlayMode: Equatable {
    case quick
    case campaign(String)
    case tournament(isFinal: Bool)
    case daily(day: Int)
}

/// What happened in a finished match, as the profile needs it.
struct MatchReport: Equatable {
    var battleID: String
    var mode: PlayMode
    var winner: Side?
    var drawn: Bool
    var playerBeast: Beast
    var arena: Arena
    var bursts: Int
    var ringOuts: Int
    /// Rounds the player lost by ring-out.
    var ringOutsTaken: Int
    /// Hits the player took inside the guard window.
    var blocks: Int
    var playerRounds: Int
    var rivalRounds: Int

    init(match: Match, battleID: String, mode: PlayMode, blocks: Int = 0) {
        self.battleID = battleID
        self.mode = mode
        winner = match.winner
        drawn = match.isDrawn
        playerBeast = match.player.core
        arena = match.arena
        bursts = match.bursts
        ringOuts = match.ringOuts
        ringOutsTaken = match.rounds.filter { $0.winner == .rival && $0.reason == .ringOut }.count
        self.blocks = blocks
        playerRounds = match.playerWins
        rivalRounds = match.rivalWins
    }
}

/// What a match paid out.
struct Reward: Equatable {
    var coins = 0
    var xp = 0
    var newBeasts: [Beast] = []
    var newAchievements: [Achievement] = []
    var levelBefore = 1
    var levelAfter = 1
    var stars = 0
    var firstClear = false
    /// The first daily win of the day, paid once.
    var dailyBonus = false

    var leveledUp: Bool { levelAfter > levelBefore }
}

enum Economy {
    static let winCoins = 40, lossCoins = 15, drawCoins = 20
    static let winXP = 100, lossXP = 40, drawXP = 60
    static let campaignClearCoins = 60
    static let bossClearCoins = 150
    static let campaignClearXP = 100
    static let tournamentCoins = 200
    static let tournamentXP = 250
    static let dailyCoins = 80
    static let dailyXP = 120
    /// Daily wins on consecutive days needed for the streak achievement.
    static let dailyStreakGoal = 3
    static let maxLevel = 30

    /// Total XP needed to reach a level: 150 for level 2, 450 for 3, 900 for 4…
    static func xpFor(level: Int) -> Int { 150 * (level - 1) * level / 2 }

    static func level(for xp: Int) -> Int {
        var level = 1
        while level < maxLevel && xpFor(level: level + 1) <= xp { level += 1 }
        return level
    }
}
