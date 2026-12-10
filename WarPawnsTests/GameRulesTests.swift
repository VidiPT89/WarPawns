import XCTest
@testable import WarPawns

/// The main game rules, run inside the app target by Xcode.
/// The wider engine suite (`scripts/test.sh`) covers the same code in more depth.
final class GameRulesTests: XCTestCase {
    private func decided(_ winner: Side, rival: PawnBuild = .preset(.tideSerpent), arena: Arena = .emberColiseum) -> Match {
        var match = Match(player: .preset(.emberLion), rival: rival, difficulty: .rookie, seed: 3, arena: arena)
        match.record(RoundResult(winner: winner, reason: .spinOut))
        match.record(RoundResult(winner: winner, reason: .ringOut))
        return match
    }

    func testEveryRoundEnds() {
        for seed in 0..<10 {
            var battle = Battle(player: .preset(Beast.allCases[seed % 8]), rival: .preset(Beast.allCases[(seed + 2) % 8]), arena: Arena.allCases[seed % Arena.allCases.count])
            battle.launch(.player, power: 0.8, angle: 0.1)
            battle.launch(.rival, power: 0.7, angle: -0.1)
            var steps = 0
            while !battle.isOver && steps < 3000 { battle.step(); steps += 1 }
            XCTAssertTrue(battle.isOver, "Round \(seed) ends")
        }
    }

    func testDashGuardAndSummonFollowTheirCooldowns() {
        var battle = Battle(player: .preset(.emberLion), rival: .preset(.stoneRam))
        battle.autoSummon = [false, false]
        battle.launch(.player, power: 0.9, angle: 0)
        battle.launch(.rival, power: 0.9, angle: 0)
        XCTAssertTrue(battle.dash(.player, toward: Vec(x: 1, y: 0)))
        XCTAssertFalse(battle.dash(.player), "Dash waits for its cooldown")
        XCTAssertTrue(battle.raiseGuard(.player))
        XCTAssertFalse(battle.raiseGuard(.player), "Guard waits for its cooldown")
        XCTAssertFalse(battle.summon(.player), "Summon needs a full bar")
    }

    func testDailyBonusIsPaidOncePerDay() {
        var progress = Progress()
        let match = decided(.player)
        let first = progress.apply(MatchReport(match: match, battleID: "d1", mode: .daily(day: 500)), match: match)
        let second = progress.apply(MatchReport(match: match, battleID: "d2", mode: .daily(day: 500)), match: match)
        XCTAssertTrue(first.dailyBonus)
        XCTAssertFalse(second.dailyBonus)
        XCTAssertEqual(progress.dailyWins, 1)
        XCTAssertEqual(DailyChallenge.forDay(500), DailyChallenge.forDay(500))
    }

    func testPerfectLaunchAddsSpinAndCharge() {
        var normal = Battle(player: .preset(.emberLion), rival: .preset(.stoneRam))
        var perfect = normal
        normal.launch(.player, power: 0.8, angle: 0)
        perfect.launch(.player, power: 0.8, angle: 0, perfect: true)
        XCTAssertEqual(perfect[.player].spin - normal[.player].spin, Physics.perfectSpin, accuracy: 1e-9)
        XCTAssertEqual(perfect[.player].meter, Physics.perfectCharge, accuracy: 1e-9)
        let band = Battle.perfectBand(seed: 7, round: 0)
        XCTAssertEqual(band.upperBound - band.lowerBound, Physics.perfectWidth, accuracy: 1e-9)
        XCTAssertGreaterThan(band.lowerBound, Physics.minimumLaunch)
    }

    func testCounterDashIsStrongerAndFree() {
        var battle = Battle(player: .preset(.emberLion), rival: .preset(.stoneRam))
        battle.launch(.player, power: 0.8, angle: 0)
        battle.launch(.rival, power: 0.8, angle: 0)
        battle[.player].counterTimer = Physics.counterWindow
        battle[.player].dashCooldown = Physics.dashCooldown
        let spin = battle[.player].spin
        XCTAssertTrue(battle.dash(.player, toward: Vec(x: 1, y: 0)))
        XCTAssertEqual(battle[.player].spin, spin)
        XCTAssertTrue(battle.drainEvents().contains(.counter(side: .player)))
        XCTAssertFalse(battle[.player].canCounter)
    }

    func testEveryMusicThemeIsACleanLoop() {
        let board = SoundBoard()
        let themes: [MusicTheme] = [.menu] + Arena.allCases.map { .arena($0) }
        for theme in themes {
            let started = Date()
            let buffer = board.renderTheme(theme)
            let seconds = Double(buffer.frameLength) / buffer.format.sampleRate
            let samples = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength))
            let peak = samples.map { abs($0) }.max() ?? 0
            let rms = (samples.reduce(0) { $0 + Double($1 * $1) } / Double(samples.count)).squareRoot()
            XCTAssertTrue(samples.allSatisfy { $0.isFinite }, "\(theme) has only real samples")
            XCTAssertLessThanOrEqual(peak, 0.81, "\(theme) never clips")
            XCTAssertGreaterThan(rms, 0.1, "\(theme) is audible")
            XCTAssertEqual(seconds, 8 * 4 * 60 / theme.recipe.bpm, accuracy: 0.01, "\(theme) is eight bars long")
            XCTAssertLessThan(abs(samples[0] - samples[samples.count - 1]), 0.25, "\(theme) loops without a click")
            print("theme \(theme): \(String(format: "%.1f", seconds)) s, peak \(peak), rms \(String(format: "%.3f", rms)), rendered in \(String(format: "%.2f", Date().timeIntervalSince(started))) s")
        }
    }

    func testRewardsArePaidOnce() {
        var progress = Progress()
        let match = decided(.player)
        let report = MatchReport(match: match, battleID: "same", mode: .quick)
        let first = progress.apply(report, match: match)
        let second = progress.apply(report, match: match)
        XCTAssertEqual(first.coins, Economy.winCoins)
        XCTAssertEqual(second.coins, 0)
        XCTAssertEqual(progress.wins, 1)
        XCTAssertEqual(progress.coins, Economy.winCoins)
        XCTAssertTrue(progress.achievements.contains(.firstWin))
    }

    func testDrawnMatchPaysTheDrawReward() {
        var match = Match(player: .preset(.emberLion), rival: .preset(.stoneRam), difficulty: .rookie, seed: 1, arena: .training)
        for _ in 0..<2 { match.record(RoundResult(winner: nil, reason: .timeUp)) }
        XCTAssertTrue(match.isTiebreak)
        XCTAssertEqual(match.nextRoundTime, Physics.tiebreakTime)
        match.record(RoundResult(winner: nil, reason: .timeUp))
        XCTAssertTrue(match.isDrawn)
        var progress = Progress()
        let reward = progress.apply(MatchReport(match: match, battleID: "draw", mode: .quick), match: match)
        XCTAssertEqual(reward.coins, Economy.drawCoins)
        XCTAssertEqual(progress.draws, 1)
    }

    func testLevelCurve() {
        XCTAssertEqual(Economy.level(for: 0), 1)
        XCTAssertEqual(Economy.level(for: 150), 2)
        XCTAssertEqual(Economy.level(for: 449), 2)
        XCTAssertEqual(Economy.level(for: 450), 3)
        XCTAssertEqual(Economy.level(for: .max / 2), Economy.maxLevel)
    }

    func testCampaignStarsAndUnlocks() {
        var progress = Progress()
        XCTAssertTrue(Campaign.isUnlocked(Campaign.encounters[0], stars: progress.campaignStars))
        XCTAssertFalse(Campaign.isUnlocked(Campaign.encounters[1], stars: progress.campaignStars))
        let match = decided(.player)
        let reward = progress.apply(MatchReport(match: match, battleID: "c", mode: .campaign("c1e1")), match: match)
        XCTAssertEqual(reward.stars, 3)
        XCTAssertTrue(reward.firstClear)
        XCTAssertTrue(Campaign.isUnlocked(Campaign.encounters[1], stars: progress.campaignStars))
    }

    func testTournamentRunsToAChampion() {
        var tournament = Tournament(player: .preset(.emberLion), wins: 0, seed: 21)
        XCTAssertEqual(tournament.bouts.count, 4)
        tournament.advance(playerWon: true)
        tournament.advance(playerWon: true)
        XCTAssertTrue(tournament.isFinal)
        tournament.advance(playerWon: true)
        XCTAssertTrue(tournament.playerWon)

        var lost = Tournament(player: .preset(.emberLion), wins: 0, seed: 21)
        lost.advance(playerWon: false)
        XCTAssertTrue(lost.isOver)
        XCTAssertNotNil(lost.champion)
        XCTAssertNotEqual(lost.champion, 0)
    }

    func testTrailShop() {
        var progress = Progress()
        XCTAssertFalse(progress.buy(.frost))
        progress.coins = TrailStyle.frost.cost
        XCTAssertTrue(progress.buy(.frost))
        XCTAssertEqual(progress.coins, 0)
        XCTAssertEqual(progress.trail, .frost)
    }

    func testSaveRoundTrip() {
        var progress = Progress()
        progress.xp = 900
        progress.coins = 42
        progress.campaignStars = ["c1e1": 2]
        progress.tournament = Tournament(player: .preset(.emberLion), wins: 0, seed: 5)
        XCTAssertEqual(Progress.decode(progress.encoded()), progress)
        XCTAssertEqual(Progress.decode(Data("not json".utf8)), Progress())
    }

    func testEveryStringExistsInBothLanguages() {
        for key in Copy.usedKeys {
            XCTAssertFalse(Copy.text(key, .pt).isEmpty, key)
            XCTAssertFalse(Copy.text(key, .en).isEmpty, key)
        }
    }

    func testAppModelPersistsProgress() throws {
        let suite = try XCTUnwrap(UserDefaults(suiteName: "WarPawnsTests.model"))
        suite.removePersistentDomain(forName: "WarPawnsTests.model")
        let model = AppModel(defaults: suite)
        model.progress.coins = 77
        model.lang = .pt
        let reopened = AppModel(defaults: suite)
        XCTAssertEqual(reopened.progress.coins, 77)
        XCTAssertEqual(reopened.lang, .pt)
        suite.removePersistentDomain(forName: "WarPawnsTests.model")
    }
}
