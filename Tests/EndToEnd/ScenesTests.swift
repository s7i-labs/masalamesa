import notify
import XCTest

/// Apple's accessibility check, on every preview scene the features have: contrast, sizes of targets, names for
/// VoiceOver and cut-off text. `kit/lane e2e settings` checks only that scene.
final class ScenesTests: Journey {
    func testEveryScreenPassesTheAccessibilityCheck() throws {
        var found = try problems(in: "light")
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        found += try problems(in: "dark and largest text", [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        XCTAssert(found.isEmpty, found.joined(separator: "\n"))
    }

    /// Opens the app once, and has it show one scene after another.
    private func problems(in look: String, _ arguments: [String] = []) throws -> [String] {
        launch(["-screen", "list"] + arguments)
        let all = find(app.staticTexts.firstMatch).label.split(whereSeparator: \.isWhitespace).map(String.init)
        let wanted = ProcessInfo.processInfo.environment["SCENES"]?.split(separator: " ").map(String.init) ?? all
        XCTAssertFalse(wanted.isEmpty)
        XCTAssert(Set(wanted).isSubset(of: all), "There are only these scenes: \(all)")
        return try wanted.flatMap { name in
            // kit/lane shows these lines as they come.
            print("scene: \(name), \(look)")
            fflush(nil)
            let shown = XCTDarwinNotificationExpectation(notificationName: "scene.shown")
            notify_post("scene.\(name)")
            wait(for: [shown], timeout: 15)
            // Waits until nothing moves.
            app.activate()
            // Contrast first and alone. The rest changes the text size, and then a list lets go of the rows below the
            // edge, so that a finding about one can't say where it is.
            return try [.contrast, .all.subtracting([.contrast, .dynamicType])].flatMap {
                try problems(on: "\(name), \(look)", $0)
            }
        }
    }

    /// What Apple's check finds wrong with the screen, leaving out what it's known to get wrong.
    private func problems(on screen: String, _ types: XCUIAccessibilityAuditType) throws -> [String] {
        var found: [String] = []
        // It says that ordinary SwiftUI text only partly follows the text size. The largest size is checked for cut-off
        // text instead, and `kit/lane shots` shows it.
        // Text that has scrolled under a pinned bar is covered, so it looks faint or cut off. The bar's own is checked.
        let pinned = app.otherElements.matching(identifier: "bottom-bar").firstMatch
        try app.performAccessibilityAudit(for: types) { issue in
            // It misjudges text on the glass of iOS's own bars.
            let bars = [self.app.navigationBars.firstMatch, self.app.tabBars.firstMatch].filter(\.exists)
            let isInBar = issue.element.map { element in bars.contains { $0.frame.intersects(element.frame) } } ?? false
            let isCovered = issue.element.map { element in
                pinned.exists && pinned.frame.intersects(element.frame)
                    && !pinned.descendants(matching: .any)[element.label].exists
            } ?? false
            let isAboutLooks = issue.auditType == .contrast || issue.auditType == .textClipped
            if !(isInBar && issue.auditType == .contrast), !(isCovered && isAboutLooks) {
                let place = issue.element?.description ?? "somewhere: \(issue.detailedDescription)"
                found.append("\(screen): \(issue.compactDescription), \(place)")
            }
            return true
        }
        return found
    }
}
