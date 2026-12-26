import XCTest

final class ItemsJourneyTests: Journey {
    func testAnItemIsStillThereAfterQuittingUntilEverythingIsDeleted() {
        launch(["-startFresh", "YES"])
        _ = find(app.staticTexts["Nothing here yet"])
        find(app.buttons["Add an item"]).tap()
        let title = find(app.textFields["Title"].firstMatch)
        title.tap()
        title.typeText("Dentist")
        app.buttons["Cancel"].tap()
        find(app.buttons["Keep editing"]).tap()
        app.buttons["Save"].tap()
        _ = find(app.staticTexts["Dentist"])
        XCTAssertFalse(app.staticTexts["Nothing here yet"].exists)

        launch()
        _ = find(app.staticTexts["Dentist"])

        find(app.tabBars.buttons["Settings"]).tap()
        find(app.buttons["Delete all data"]).tap()
        find(app.alerts.buttons["Delete"]).tap()
        app.tabBars.buttons["Items"].tap()
        _ = find(app.staticTexts["Nothing here yet"])
    }
}
