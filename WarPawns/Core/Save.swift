import Foundation

/// Everything the stadium remembers between launches. Stored as JSON on the device.
struct Progress: Codable, Equatable {
    var wins = 0
    var losses = 0
    var draws = 0
    var ringOuts = 0
    var bursts = 0
    var streak = 0
    var bestStreak = 0
    var forged = PawnBuild.preset(.emberLion)
    var selected: PawnChoice = .preset(.emberLion)
    var hasLaunched = false
    var xp = 0
    var coins = 0
    var achievements: Set<Achievement> = []
    /// Best stars per campaign encounter id.
    var campaignStars: [String: Int] = [:]
    var arenasWon: Set<Arena> = []
    var blocks = 0
    var tournamentsWon = 0
    var trail: TrailStyle = .beast
    var ownedTrails: Set<TrailStyle> = [.beast]
    /// A tournament in progress, kept across launches.
    var tournament: Tournament?
    /// Ids of matches already paid out, so a reward can never be counted twice.
    var rewardedBattles: [String] = []
    /// The last day a daily challenge was won, as `DailyChallenge.day`.
    var dailyDay: Int?
    /// Daily challenges won on consecutive days, ending with `dailyDay`.
    var dailyStreak = 0
    var dailyWins = 0
    var perfectLaunches = 0
    var counters = 0

    init() {}

    private enum CodingKeys: String, CodingKey {
        case wins, losses, draws, ringOuts, bursts, streak, bestStreak, forged, selected, hasLaunched
        case xp, coins, achievements, campaignStars, arenasWon, blocks, tournamentsWon, trail, ownedTrails, tournament, rewardedBattles
        case dailyDay, dailyStreak, dailyWins, perfectLaunches, counters
    }

    /// Every field is optional on the way in, so an older or newer save never fails to load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        wins = (try? c.decodeIfPresent(Int.self, forKey: .wins)) ?? 0
        losses = (try? c.decodeIfPresent(Int.self, forKey: .losses)) ?? 0
        draws = (try? c.decodeIfPresent(Int.self, forKey: .draws)) ?? 0
        ringOuts = (try? c.decodeIfPresent(Int.self, forKey: .ringOuts)) ?? 0
        bursts = (try? c.decodeIfPresent(Int.self, forKey: .bursts)) ?? 0
        streak = (try? c.decodeIfPresent(Int.self, forKey: .streak)) ?? 0
        bestStreak = (try? c.decodeIfPresent(Int.self, forKey: .bestStreak)) ?? 0
        forged = (try? c.decodeIfPresent(PawnBuild.self, forKey: .forged)) ?? PawnBuild.preset(.emberLion)
        selected = (try? c.decodeIfPresent(PawnChoice.self, forKey: .selected)) ?? .preset(.emberLion)
        hasLaunched = (try? c.decodeIfPresent(Bool.self, forKey: .hasLaunched)) ?? false
        xp = max(0, (try? c.decodeIfPresent(Int.self, forKey: .xp)) ?? 0)
        coins = max(0, (try? c.decodeIfPresent(Int.self, forKey: .coins)) ?? 0)
        achievements = Progress.lenientSet(c, .achievements)
        campaignStars = (try? c.decodeIfPresent([String: Int].self, forKey: .campaignStars)) ?? [:]
        arenasWon = Progress.lenientSet(c, .arenasWon)
        blocks = (try? c.decodeIfPresent(Int.self, forKey: .blocks)) ?? 0
        tournamentsWon = (try? c.decodeIfPresent(Int.self, forKey: .tournamentsWon)) ?? 0
        ownedTrails = Progress.lenientSet(c, .ownedTrails).union([.beast])
        trail = (try? c.decodeIfPresent(TrailStyle.self, forKey: .trail)) ?? .beast
        if !ownedTrails.contains(trail) { trail = .beast }
        tournament = try? c.decodeIfPresent(Tournament.self, forKey: .tournament)
        rewardedBattles = (try? c.decodeIfPresent([String].self, forKey: .rewardedBattles)) ?? []
        dailyDay = try? c.decodeIfPresent(Int.self, forKey: .dailyDay)
        dailyStreak = max(0, (try? c.decodeIfPresent(Int.self, forKey: .dailyStreak)) ?? 0)
        dailyWins = max(0, (try? c.decodeIfPresent(Int.self, forKey: .dailyWins)) ?? 0)
        perfectLaunches = max(0, (try? c.decodeIfPresent(Int.self, forKey: .perfectLaunches)) ?? 0)
        counters = max(0, (try? c.decodeIfPresent(Int.self, forKey: .counters)) ?? 0)
        if !forged.core.isUnlocked(wins: wins) { forged.core = .emberLion }
        if case .preset(let beast) = selected, !beast.isUnlocked(wins: wins) { selected = .preset(.emberLion) }
    }

    /// Unknown values (from a newer version) are skipped instead of failing the whole save.
    private static func lenientSet<T: RawRepresentable & Hashable>(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> Set<T> where T.RawValue == String {
        let raw = (try? c.decodeIfPresent([String].self, forKey: key)) ?? []
        return Set(raw.compactMap(T.init(rawValue:)))
    }

    var level: Int { Economy.level(for: xp) }

    /// Progress through the current level, from 0 to 1.
    var levelFraction: Double {
        guard level < Economy.maxLevel else { return 1 }
        let low = Economy.xpFor(level: level), high = Economy.xpFor(level: level + 1)
        return Double(xp - low) / Double(high - low)
    }

    var xpToNext: Int { level < Economy.maxLevel ? Economy.xpFor(level: level + 1) - xp : 0 }

    /// Pays out a finished match once. Calling it again with the same battle id changes nothing.
    @discardableResult
    mutating func apply(_ report: MatchReport, match: Match) -> Reward {
        var reward = Reward()
        reward.levelBefore = level
        reward.levelAfter = level
        guard !rewardedBattles.contains(report.battleID), report.winner != nil || report.drawn else { return reward }
        rewardedBattles.append(report.battleID)
        if rewardedBattles.count > 60 { rewardedBattles.removeFirst(rewardedBattles.count - 60) }

        let achievedBefore = achievements
        reward.newBeasts = record(match: match)
        blocks += report.blocks

        switch report.winner {
        case .player:
            reward.coins += Economy.winCoins
            reward.xp += Economy.winXP
            arenasWon.insert(report.arena)
        case .rival:
            reward.coins += Economy.lossCoins
            reward.xp += Economy.lossXP
        case nil:
            draws += 1
            reward.coins += Economy.drawCoins
            reward.xp += Economy.drawXP
        }

        switch report.mode {
        case .quick:
            break
        case .campaign(let id):
            if let encounter = Campaign.encounter(id) {
                let stars = Encounter.stars(for: report)
                let before = campaignStars[id] ?? 0
                reward.stars = stars
                if stars > 0 && before == 0 {
                    reward.firstClear = true
                    reward.coins += encounter.isBoss ? Economy.bossClearCoins : Economy.campaignClearCoins
                    reward.xp += Economy.campaignClearXP
                }
                campaignStars[id] = max(before, stars)
            }
        case .tournament(let isFinal):
            if isFinal && report.winner == .player {
                tournamentsWon += 1
                reward.coins += Economy.tournamentCoins
                reward.xp += Economy.tournamentXP
            }
        case .daily(let day):
            if report.winner == .player && !dailyDone(day) {
                dailyStreak = dailyDay == day - 1 ? dailyStreak + 1 : 1
                dailyDay = day
                dailyWins += 1
                reward.dailyBonus = true
                reward.coins += Economy.dailyCoins
                reward.xp += Economy.dailyXP
            }
        }

        coins += reward.coins
        xp += reward.xp
        reward.levelAfter = level
        refreshAchievements()
        reward.newAchievements = Achievement.allCases.filter { achievements.contains($0) && !achievedBefore.contains($0) }
        return reward
    }

    /// Unlocks every achievement whose condition holds now. Achievements are never taken away.
    mutating func refreshAchievements() {
        if wins >= 1 { achievements.insert(.firstWin) }
        if bursts >= 1 { achievements.insert(.firstSummon) }
        if unlocked.count >= 4 { achievements.insert(.fourBeasts) }
        if blocks >= 1 { achievements.insert(.timedGuard) }
        if Set(Arena.battleArenas).isSubset(of: arenasWon) { achievements.insert(.allArenas) }
        if Campaign.isComplete(campaignStars) { achievements.insert(.campaign) }
        if tournamentsWon >= 1 { achievements.insert(.tournament) }
        if dailyStreak >= Economy.dailyStreakGoal { achievements.insert(.dailyStreak) }
        if counters >= 1 { achievements.insert(.counterStrike) }
    }

    /// Whether the daily challenge of this day has already been won.
    func dailyDone(_ day: Int) -> Bool { dailyDay.map { $0 >= day } ?? false }

    /// The streak as it stands today: it lapses once a whole day goes by without a daily win.
    func currentDailyStreak(today: Int) -> Int {
        guard let dailyDay, dailyDay >= today - 1 else { return 0 }
        return dailyStreak
    }

    /// Buys a trail if it is affordable and not owned. Returns whether it was bought.
    @discardableResult
    mutating func buy(_ style: TrailStyle) -> Bool {
        guard !ownedTrails.contains(style), coins >= style.cost else { return false }
        coins -= style.cost
        ownedTrails.insert(style)
        trail = style
        return true
    }

    var unlocked: [Beast] { Beast.allCases.filter { $0.isUnlocked(wins: wins) } }

    func winsToGo(_ beast: Beast) -> Int { max(0, beast.unlockWins - wins) }

    var isEmpty: Bool {
        wins == 0 && losses == 0 && draws == 0 && ringOuts == 0 && bursts == 0 && streak == 0 && bestStreak == 0 && xp == 0 && coins == 0
    }

    func build(for choice: PawnChoice) -> PawnBuild {
        switch choice {
        case .preset(let beast): return PawnBuild.preset(beast)
        case .forged: return forged
        }
    }

    /// Records a finished match and returns the beasts that woke because of it.
    @discardableResult
    mutating func record(match: Match) -> [Beast] {
        guard match.isOver else { return [] }
        let before = Set(unlocked)
        switch match.winner {
        case .player:
            wins += 1
            streak += 1
            bestStreak = max(bestStreak, streak)
        case .rival:
            losses += 1
            streak = 0
        case nil:
            // A drawn match neither extends nor breaks the streak.
            break
        }
        ringOuts += match.ringOuts
        bursts += match.bursts
        perfectLaunches += match.perfects
        counters += match.counters
        return unlocked.filter { !before.contains($0) }
    }

    /// Clears records, unlocks and the forged pawn. Preferences live elsewhere.
    mutating func reset() {
        self = Progress()
    }

    func encoded() -> Data? { try? JSONEncoder().encode(self) }

    static func decode(_ data: Data?) -> Progress {
        guard let data, let progress = try? JSONDecoder().decode(Progress.self, from: data) else { return Progress() }
        return progress
    }
}
