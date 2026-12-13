import XCTest

/// Walks the main screens on a clean store, in English.
final class WarPawnsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func reveal(_ id: String) -> XCUIElement {
        let target = element(id)
        var tries = 0
        while !target.isHittable && tries < 6 {
            app.swipeUp()
            tries += 1
        }
        return target
    }

    func testHomeOffersEveryMode() {
        for id in ["battle", "campaign", "tournament", "daily", "training", "collection", "forge", "profile"] {
            XCTAssertTrue(reveal("home.\(id)").waitForExistence(timeout: 5), "Home shows \(id)")
        }
    }

    func testBattleLaunchesAndShowsActions() {
        element("home.battle").tap()
        let start = element("battle.start")
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        let stadium = element("battle.stadium")
        XCTAssertTrue(stadium.waitForExistence(timeout: 5))
        sleep(4) // the VS card, then the 3-2-1 countdown
        let from = stadium.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        let to = stadium.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1.35))
        from.press(forDuration: 0.1, thenDragTo: to)
        XCTAssertTrue(element("action.bolt.fill").waitForExistence(timeout: 5), "The dash button appears once the pawns are launched")
        XCTAssertTrue(element("action.shield.fill").exists)
        XCTAssertTrue(element("action.sparkles").exists)
    }

    func testLandscapeBattleOnIPadFillsTheHeight() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "landscape layout is for iPad")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let battle = element("home.battle")
        XCTAssertTrue(battle.waitForExistence(timeout: 5))
        sleep(2) // let the rotation settle before tapping
        battle.tap()
        let start = element("battle.start")
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        let stadium = element("battle.stadium")
        XCTAssertTrue(stadium.waitForExistence(timeout: 5))
        sleep(4)
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(window.width, window.height, "the iPad is in landscape")
        XCTAssertGreaterThan(stadium.frame.height, window.height * 0.75, "the stadium takes most of the height")
        XCTAssertLessThan(stadium.frame.maxX, window.width * 0.72, "the scoreboard and buttons have their own column")
        let from = stadium.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        let to = stadium.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1.1))
        from.press(forDuration: 0.1, thenDragTo: to)
        let dash = element("action.bolt.fill")
        XCTAssertTrue(dash.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(dash.frame.minX, stadium.frame.maxX, "the buttons sit beside the stadium")
    }

        func testNewcomerHintOpensTraining() {
        let hint = element("home.newHere")
        XCTAssertTrue(hint.waitForExistence(timeout: 5), "A clean store shows the Training hint")
        hint.tap()
        XCTAssertTrue(element("battle.start").waitForExistence(timeout: 5))
    }

    func testBattleCanBeClosed() {
        element("home.battle").tap()
        XCTAssertTrue(element("battle.close").waitForExistence(timeout: 5))
        element("battle.close").tap()
        XCTAssertTrue(element("home.battle").waitForExistence(timeout: 5))
    }

    func testCampaignOpensOnlyTheFirstEncounter() {
        reveal("home.campaign").tap()
        let first = element("encounter.c1e1")
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(first.isEnabled)
        XCTAssertFalse(element("encounter.c1e2").isEnabled)
    }

    func testTournamentStarts() {
        reveal("home.tournament").tap()
        let start = element("startTournament")
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        XCTAssertTrue(element("nextBout").waitForExistence(timeout: 5))
    }

    /// The first bout opens on the pick screen, not on an empty black cover.
    func testTournamentBoutOpensWithContent() {
        reveal("home.tournament").tap()
        let start = element("startTournament")
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        let next = element("nextBout")
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(element("battle.start").waitForExistence(timeout: 5))
        XCTAssertTrue(element("battle.close").exists)
    }

    /// Leaving a tournament bout from the pause menu counts as a loss: the bracket shows the player out.
    func testLeavingATournamentBoutKnocksThePlayerOut() {
        reveal("home.tournament").tap()
        XCTAssertTrue(element("startTournament").waitForExistence(timeout: 5))
        element("startTournament").tap()
        XCTAssertTrue(element("nextBout").waitForExistence(timeout: 5))
        element("nextBout").tap()
        XCTAssertTrue(element("battle.start").waitForExistence(timeout: 5))
        element("battle.start").tap()
        let pause = element("battle.pause")
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        pause.tap()
        let quit = element("battle.quit")
        XCTAssertTrue(quit.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["In the tournament, leaving counts as a loss."].exists)
        quit.tap()
        XCTAssertTrue(app.staticTexts["Knocked out"].waitForExistence(timeout: 5))
    }

    func testDailyChallengeOpensWithItsRival() {
        reveal("home.daily").tap()
        XCTAssertTrue(app.staticTexts["Daily Challenge"].waitForExistence(timeout: 5))
        XCTAssertTrue(element("battle.start").exists)
        element("battle.close").tap()
        XCTAssertTrue(element("home.battle").waitForExistence(timeout: 5))
    }

    func testPlayerBarOpensProfile() {
        let bar = element("home.playerBar")
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        bar.tap()
        XCTAssertTrue(app.staticTexts["Profile"].waitForExistence(timeout: 5))
    }

    func testProfileShowsLevelOne() {
        reveal("home.profile").tap()
        XCTAssertTrue(app.staticTexts["Level 1"].waitForExistence(timeout: 5))
    }

    func testMusicHasItsOwnSwitch() {
        element("home.settings").tap()
        let music = app.switches["Music"]
        XCTAssertTrue(music.waitForExistence(timeout: 8))
        XCTAssertTrue(app.switches["Sound"].exists)
        XCTAssertTrue(app.switches["Haptics"].exists)
        XCTAssertEqual(music.value as? String, "0")
        // The inner control, so the tap lands on the switch itself and never outside the sheet on iPad.
        let knob = music.switches.firstMatch
        (knob.exists ? knob : music).tap()
        XCTAssertEqual(music.value as? String, "1")
        XCTAssertTrue(element("settings.musicVolume").waitForExistence(timeout: 3), "the volume slider shows once music is on")
        XCTAssertEqual(app.switches["Sound"].value as? String, "0", "music and sound are separate")
    }

    func testLanguageSwitchesToPortuguese() {
        element("home.settings").tap()
        let pt = app.buttons["PT-PT"]
        XCTAssertTrue(pt.waitForExistence(timeout: 5))
        pt.tap()
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.buttons["Batalha"].waitForExistence(timeout: 5))
    }
}
