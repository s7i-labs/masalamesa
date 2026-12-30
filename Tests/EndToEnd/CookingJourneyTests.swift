import XCTest

final class CookingJourneyTests: Journey {
    func testCookingIsStillThereAfterQuittingUntilEverythingIsDeleted() {
        launch(["-startFresh", "YES"])
        find(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Masala Mac and Cheese'")).firstMatch).tap()
        find(app.buttons["Add to favorites"]).tap()
        _ = find(app.buttons["Remove from favorites"])
        // Half of it, for the steps too.
        find(app.buttons["Half the recipe"]).tap()
        find(app.buttons["Start cooking"]).tap()

        // The step says how much.
        _ = find(step("1 1/2 cups (6 oz) grated cheddar"))
        lookAtTheIngredients()
        // What comes next can be read too, and it isn't the one they're on.
        let sliced = NSPredicate(format: "identifier == 'step' AND label CONTAINS 'Slice the green chiles'")
        let next = find(app.descendants(matching: .any).matching(sliced).firstMatch)
        XCTAssertFalse(next.isSelected)
        // On by swiping, and back to look something up.
        find(step("Grate the cheddar")).swipeUp()
        find(step("Slice the green chiles")).swipeDown()
        find(step("Grate the cheddar")).swipeUp()
        find(step("Slice the green chiles")).swipeUp()
        find(step("Turn the oven on")).swipeUp()
        // This one starts its timer, and iOS asks about alarms the first time. The simulator (iOS 27.2) can't
        // show that question and refuses by itself, so only a real iPhone shows whether alarms ring.
        _ = find(step("Boil the macaroni"))
        app.buttons["Next"].tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 10) { allow.tap() }
        _ = find(app.buttons["Cancel Macaroni"])
        // Closing shows the recipe, and where they are in it.
        app.buttons["Close"].tap()
        _ = find(app.buttons.containing(NSPredicate(format: "label CONTAINS 'here' AND label CONTAINS 'Melt'"))
            .firstMatch)
        readFromTheOverview()
        find(tab("Timers")).tap()
        _ = find(app.buttons["Cancel Macaroni"])

        launch()
        find(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Keep cooking'")).firstMatch).tap()
        _ = find(step("Melt the butter"))
        _ = find(app.buttons["Cancel Macaroni"])
        // Its timer goes on when they look back at the step.
        app.buttons["Back"].tap()
        _ = find(step("Boil the macaroni"))
        _ = find(app.buttons["Cancel Macaroni"])
        // The cheese waits for the macaroni. They can read on, but the bake doesn't start.
        goOn(to: ["Melt the butter", "Whisk in the milk", "Take it off the heat", "Top with breadcrumbs"])
        find(app.buttons["Go to step 7"]).tap()
        _ = find(step("Take it off the heat"))
        find(step("Take it off the heat")).swipeUp()
        find(step("Top with breadcrumbs")).swipeDown()
        _ = find(step("Take it off the heat"))
        XCTAssertFalse(app.buttons["Cancel Bake"].exists)
        app.buttons["Close"].tap()
        find(app.navigationBars.buttons["Recipes"]).tap()

        find(tab("Settings")).tap()
        find(app.buttons["Delete all data"]).tap()
        find(app.alerts.buttons["Delete"]).tap()
        tab("Recipes").tap()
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

        let start = find(question).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -260)))
        _ = find(step("Crisp the quesadillas"))
        XCTAssertFalse(app.staticTexts["165°F"].exists)
    }

    func testQuittingWithTheStepsOpenComesBackToThem() {
        launch(["-startFresh", "YES"])
        find(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Masala Mac and Cheese'")).firstMatch).tap()
        find(app.buttons["Start cooking"]).tap()
        _ = find(step("Grate the cheddar"))
        goOn(to: ["Slice the green chiles"])
        launch()
        _ = find(step("Slice the green chiles"))
        // Closed by hand, they stay closed.
        app.buttons["Close"].tap()
        find(app.buttons["Add a note"]).tap()
        // On the keys on screen. `typeText` acts as a keyboard that's plugged in: the one on screen hides, the next
        // touch brings it back, and on iPad that moved this sheet from under the tap on Save.
        for key in ["M", "i", "l", "d"] { find(app.keys[key]).tap() }
        app.buttons["Save"].tap()
        _ = find(app.staticTexts["Mild"])
        launch()
        _ = find(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Keep cooking'")).firstMatch)
        XCTAssertFalse(step("Slice the green chiles").exists)
        turnFromAnotherDish()
    }

    /// With a second dish on, the first is one menu away, on the step it was at.
    private func turnFromAnotherDish() {
        find(app.buttons["Vegetarian"]).tap()
        find(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Rajma Chili'")).firstMatch).tap()
        find(app.buttons["Start cooking"]).tap()
        find(app.navigationBars["Rajma Chili"].buttons["Rajma Chili"]).tap()
        find(app.buttons["Masala Mac and Cheese"]).tap()
        _ = find(step("Slice the green chiles"))
        // The recipe behind the steps is this one too.
        app.buttons["Close"].tap()
        _ = find(app.staticTexts["Mild"])
    }

    private func goOn(to steps: [String]) {
        for next in steps {
            app.buttons["Next"].tap()
            _ = find(step(next))
        }
    }

    /// A step in the overview opens at that step, and one further on is only read.
    private func readFromTheOverview() {
        find(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Whisk in the milk'")).firstMatch).tap()
        find(app.buttons["Go to step 5"]).tap()
        _ = find(step("Melt the butter"))
        app.buttons["Close"].tap()
    }

    /// All of them are a tap away.
    private func lookAtTheIngredients() {
        let button = app.buttons["Ingredients"]
        // An iPad shows them beside the steps.
        if button.exists { button.tap() }
        _ = find(app.descendants(matching: .any)["½ lb elbow macaroni"].firstMatch)
        let close = app.navigationBars["Ingredients"].buttons["Close"]
        if close.exists { close.tap() }
    }

    /// The step they're on. The others can be read too, but aren't selected.
    private func step(_ text: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'step' AND selected == true AND label CONTAINS %@", text))
            .firstMatch
    }
}
