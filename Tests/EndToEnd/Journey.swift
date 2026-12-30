import XCTest

/// What journeys through the running app share. A journey is for what no smaller test can show: that the screens are
/// joined up. Run them with `kit/lane e2e`. See docs/testing.md before adding one.
@MainActor
class Journey: XCTestCase {
    let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func launch(_ arguments: [String] = []) {
        app.terminate()
        // The same language and region everywhere.
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-downloads", "NO"] + arguments
        app.launch()
    }

    /// One of the app's tabs. An iPad has them at the top, and doesn't call that a tab bar.
    func tab(_ name: String) -> XCUIElement {
        app.buttons[name].firstMatch
    }

    /// Waits rather than sleeps. A failure prints what was on screen.
    func find(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        // Looks first, because waiting takes a second even for what's already there.
        if !element.exists, !element.waitForExistence(timeout: 15) {
            XCTFail("Not on screen: \(element)\n\(app.debugDescription)", file: file, line: line)
        }
        return element
    }
}
