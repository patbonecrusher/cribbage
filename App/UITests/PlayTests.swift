import XCTest

/// Plays a whole hand by touch from a prepared deal: lay two cards away, play the cards out, and sit through the show.
final class PlayTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        // The player deals and holds 4-5-5-6 with the jack of diamonds and the king of spades.
        app.launchArguments = ["-demo", "discard", "-demoFrozen", "YES", "-autoCount", "NO"]
        app.launch()
    }

    private var hand: XCUIElementQuery { app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'hand-'")) }

    private func waitForValue(_ element: XCUIElement, _ value: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: element)
        XCTAssertEqual(XCTWaiter().wait(for: [found], timeout: 5), .completed, "\(element.label) is not \(value)", file: file, line: line)
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    /// Turned sideways the table sits beside the scores, and everything can still be reached.
    func testPlaysSideways() {
        XCUIDevice.shared.orientation = .landscapeLeft
        let discard = app.buttons["discard"]
        XCTAssertTrue(discard.waitForExistence(timeout: 10))
        app.buttons["Jack of diamonds"].tap()
        app.buttons["King of spades"].tap()
        XCTAssertTrue(discard.isHittable)
        discard.tap()
        XCTAssertTrue(app.buttons["Hint"].isHittable)
        XCTAssertTrue(app.buttons["Menu"].isHittable)
        XCTAssertEqual(hand.count, 4)
    }

    func testDiscardPlayAndShow() {
        let discard = app.buttons["discard"]
        XCTAssertTrue(discard.waitForExistence(timeout: 10))
        XCTAssertEqual(hand.count, 6)
        XCTAssertFalse(discard.isEnabled)

        // Pick three cards: the third takes the place of the first. Then put one back and pick it again.
        app.buttons["Four of clubs"].tap()
        app.buttons["Jack of diamonds"].tap()
        waitForValue(app.buttons["Four of clubs"], "selected")
        app.buttons["King of spades"].tap()
        waitForValue(app.buttons["King of spades"], "selected")
        waitForValue(app.buttons["Four of clubs"], "")
        XCTAssertTrue(discard.isEnabled)
        app.buttons["King of spades"].tap()
        waitForValue(app.buttons["King of spades"], "")
        XCTAssertFalse(discard.isEnabled)
        app.buttons["King of spades"].tap()
        waitForValue(app.buttons["King of spades"], "selected")
        discard.tap()

        // The play: lay any card that fits, say go when none does, until the first hand is counted.
        let carryOn = app.buttons["Continue"]
        let go = app.buttons["Go"]
        let playable = hand.matching(NSPredicate(format: "value == 'playable'"))
        var played = 0
        for _ in 0..<60 where !carryOn.exists {
            if go.exists {
                go.tap()
            } else if playable.firstMatch.exists {
                playable.firstMatch.tap()
                played += 1
            }
            usleep(150_000)
        }
        XCTAssertEqual(played, 4, "all four cards were played")

        // The show: the computer's hand, the player's, then the player's crib. Whatever the starter, 4-5-5-6 is
        // worth at least twelve: two fifteens, a pair and two runs of three.
        XCTAssertTrue(carryOn.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Computer's hand"].exists)
        carryOn.tap()
        XCTAssertTrue(app.staticTexts["Your hand"].waitForExistence(timeout: 5))
        let total = Int(app.staticTexts["show-total"].label.split(separator: " ")[0]) ?? 0
        XCTAssertGreaterThanOrEqual(total, 12)
        carryOn.tap()
        XCTAssertTrue(app.staticTexts["Your crib"].waitForExistence(timeout: 5))
        carryOn.tap()

        // The deal passes to the computer and a new hand is dealt.
        XCTAssertTrue(discard.waitForExistence(timeout: 10))
        XCTAssertEqual(discard.label, "To Computer's Crib")
        XCTAssertEqual(hand.count, 6)
    }

    /// A first match opens on the how-to-play page, and the menu brings it back.
    func testHowToPlayIsOfferedOnce() {
        let app = XCUIApplication()
        app.launchArguments = ["-seenHowToPlay", "NO", "-demoLandscape", "NO"]
        app.launch()
        app.buttons["New Match"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.navigationBars["How to Play"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["help-done"].label, "Skip")
        XCTAssertTrue(app.buttons["Start Playing"].exists)
        app.buttons["help-done"].tap()
        // The deal waited for the page to be put away.
        XCTAssertTrue(app.buttons["discard"].waitForExistence(timeout: 15))

        app.buttons["Menu"].tap()
        app.buttons["How to Play"].tap()
        XCTAssertTrue(app.navigationBars["How to Play"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["help-done"].label, "Done")
        app.buttons["help-done"].tap()
        XCTAssertTrue(app.buttons["discard"].waitForExistence(timeout: 5))
    }

    /// With muggins on, the player says what the hand is worth and the computer takes what they miss.
    func testCountingYourOwnHand() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "show", "-demoFrozen", "YES", "-autoCount", "NO", "-counting", "muggins", "-demoLandscape", "NO"]
        app.launch()
        XCTAssertTrue(app.buttons["claim"].waitForExistence(timeout: 10))
        // Tapping the button without counting asks first.
        app.buttons["claim"].tap()
        XCTAssertTrue(app.alerts["Claim no points?"].waitForExistence(timeout: 5))
        app.alerts.buttons["Count Again"].tap()
        // The hand is worth 24.
        app.pickerWheels.firstMatch.adjust(toPickerWheelValue: "20")
        app.buttons["claim"].tap()
        let verdict = app.staticTexts["show-verdict"]
        XCTAssertTrue(verdict.waitForExistence(timeout: 5))
        XCTAssertTrue(verdict.label.contains("Computer takes 4"), verdict.label)

        // The count goes into the statistics.
        app.buttons["Continue"].tap()
        app.buttons["Menu"].tap()
        app.buttons["Main Menu"].tap()
        app.buttons["Stats"].tap()
        // Further down the list than fits on screen once there are records against a few levels.
        let lost = app.staticTexts["Lost to muggins"]
        for _ in 0..<4 where !lost.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(lost.exists)
    }
}
