import XCTest

/// Walks the main screens on a clean store, in English.
final class WarPawnsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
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

    func testLanguageSwitchesToPortuguese() {
        element("home.settings").tap()
        let pt = app.buttons["PT-PT"]
        XCTAssertTrue(pt.waitForExistence(timeout: 5))
        pt.tap()
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.buttons["Batalha"].waitForExistence(timeout: 5))
    }
}
