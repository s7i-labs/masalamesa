import XCTest

final class CookingJourneyTests: Journey {
    func testCookingIsStillThereAfterQuittingUntilEverythingIsDeleted() {
        launch(["-startFresh", "YES"])
        find(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Masala Mac and Cheese'")).firstMatch).tap()
        find(app.buttons["Add to favorites"]).tap()
        _ = find(app.buttons["Remove from favorites"])
        find(app.buttons["Start cooking"]).tap()

        // The card says how much.
        _ = find(card("3 cups (12 oz) grated cheddar"))
        // One put off, by swiping, and the rest done.
        swipe("Grate the cheddar", to: .left)
        swipe("Slice the green chiles", to: .right)
        find(card("Turn the oven on")).swipeRight()
        find(card("Grate the cheddar")).swipeRight()
        // This one starts its timer, and iOS asks about alarms the first time. The simulator (iOS 27.2) can't
        // show that question and refuses by itself, so only a real iPhone shows whether alarms ring.
        _ = find(card("Boil the macaroni"))
        app.buttons["Done"].tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 10) { allow.tap() }
        _ = find(app.buttons["Cancel Macaroni"])
        app.buttons["Close"].tap()
        find(app.tabBars.buttons["Timers"]).tap()
        _ = find(app.buttons["Cancel Macaroni"])

        launch()
        find(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Keep cooking'")).firstMatch).tap()
        _ = find(card("Melt the butter"))
        _ = find(app.buttons["Cancel Macaroni"])
        app.buttons["Undo"].tap()
        _ = find(card("Boil the macaroni"))
        XCTAssertTrue(app.buttons["Cancel Macaroni"].waitForNonExistence(timeout: 5))
        app.buttons["Close"].tap()

        find(app.tabBars.buttons["Settings"]).tap()
        find(app.buttons["Delete all data"]).tap()
        find(app.alerts.buttons["Delete"]).tap()
        app.tabBars.buttons["Recipes"].tap()
        find(app.buttons["Favorites"]).tap()
        _ = find(app.staticTexts["No favorites yet"])
    }

    func testTheMeatQuestionOpensAndSwipingAcrossItDoesNot() {
        launch(["-screen", "cooking-meat"])
        let question = app.buttons["Is the meat ready?"]
        find(question).tap()
        _ = find(app.staticTexts["165°F"])
        find(app.navigationBars.buttons["Close"].firstMatch).tap()
        XCTAssertTrue(app.staticTexts["165°F"].waitForNonExistence(timeout: 5))

        let start = find(question).coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 260, dy: 0)))
        _ = find(card("Crisp the quesadillas"))
        XCTAssertFalse(app.staticTexts["165°F"].exists)
    }

    private enum Side { case left, right }

    private func swipe(_ text: String, to side: Side) {
        let card = find(card(text))
        if side == .left { card.swipeLeft() } else { card.swipeRight() }
    }

    private func card(_ text: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'step' AND label CONTAINS %@", text)).firstMatch
    }
}
