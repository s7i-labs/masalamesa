import notify
import XCTest

/// Apple's accessibility check, on every preview scene the features have: contrast, sizes of targets, names for
/// VoiceOver and cut-off text. `kit/lane e2e settings` checks only that scene.
final class ScenesTests: Journey {
    /// Two tests, because each may take 3 minutes and an iPad is slow.
    func testEveryScreenPassesTheAccessibilityCheckInLight() throws {
        try check("light", ["-look", "light"])
    }

    func testEveryScreenPassesTheAccessibilityCheckInDarkAndLargestText() throws {
        try check("dark and largest text", [
            "-look", "dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
    }

    /// Opens the app once, and has it show one scene after another.
    private func check(_ look: String, _ arguments: [String]) throws {
        launch(["-screen", "list"] + arguments)
        let all = find(app.staticTexts.firstMatch).label.split(whereSeparator: \.isWhitespace).map(String.init)
        let wanted = ProcessInfo.processInfo.environment["SCENES"]?.split(separator: " ").map(String.init) ?? all
        XCTAssertFalse(wanted.isEmpty)
        XCTAssert(Set(wanted).isSubset(of: all), "There are only these scenes: \(all)")
        let found = try wanted.flatMap { name in
            // kit/lane shows these lines as they come.
            print("scene: \(name), \(look)")
            fflush(nil)
            let shown = XCTDarwinNotificationExpectation(notificationName: "scene.shown")
            notify_post("scene.\(name)")
            wait(for: [shown], timeout: 15)
            // Waits until nothing moves.
            app.activate()
            return try problems().map { "\(name), \(look): \($0)" }
        }
        XCTAssert(found.isEmpty, found.joined(separator: "\n"))
    }

    /// What Apple's check finds wrong with the screen, leaving out what it's known to get wrong.
    private func problems() throws -> [String] {
        // Asked once: each question about the screen takes a moment, and on an iPad they added up to minutes.
        let layout = try Layout(app.snapshot())
        // Contrast first and alone. The rest changes the text size, and then a list lets go of the rows below the edge,
        // so that a finding about one can't say where it is.
        var faint = try findings(.contrast, layout)
        // It isn't always sure of itself. Text that's really too faint is found every time.
        if !faint.isEmpty {
            let again = try findings(.contrast, layout)
            for one in Set(faint).symmetricDifference(again) { print("left out, found only once: \(one)") }
            faint.removeAll { !again.contains($0) }
        }
        // It says that ordinary SwiftUI text only partly follows the text size. The largest size is checked for cut-off
        // text instead, and `kit/lane shots` shows it.
        return try faint + findings(.all.subtracting([.contrast, .dynamicType]), layout)
    }

    private func findings(_ types: XCUIAccessibilityAuditType, _ layout: Layout) throws -> [String] {
        var found: [String] = []
        try app.performAccessibilityAudit(for: types) { issue in
            let part = try? issue.element?.snapshot()
            let place = part.map { "\"\($0.label)\" \($0.identifier) at \($0.frame.integral)" }
                ?? issue.element?.description ?? "somewhere: \(issue.detailedDescription)"
            let finding = "\(issue.compactDescription), \(place)"
            if let reason = layout.excuse(issue.auditType, part, isNowhere: issue.element == nil) {
                // Only in build/e2e.log, to look up what was let through.
                print("left out, \(reason): \(finding)")
            } else {
                found.append(finding)
            }
            return true
        }
        return found
    }
}

/// Where things are on the screen, to recognise what Apple's check gets wrong. Each reason covers one mistake that
/// we've seen it make, so a new one needs a screen that shows it. docs/testing.md has the names to give to parts of an
/// app.
@MainActor
private struct Layout {
    private let window: CGRect
    private let parts: [any XCUIElementSnapshot]

    init(_ app: any XCUIElementSnapshot) {
        window = app.frame
        parts = Self.all(in: app)
    }

    private static func all(in part: any XCUIElementSnapshot) -> [any XCUIElementSnapshot] {
        [part] + part.children.flatMap(all)
    }

    private func frames(_ type: XCUIElement.ElementType) -> [CGRect] {
        parts.filter { $0.elementType == type }.map(\.frame)
    }

    private func named(_ identifier: String, touch frame: CGRect) -> [any XCUIElementSnapshot] {
        parts.filter { $0.identifier == identifier && $0.frame.intersects(frame) }
    }

    /// Why a finding isn't one, or nil if it is.
    func excuse(_ type: XCUIAccessibilityAuditType, _ part: (any XCUIElementSnapshot)?, isNowhere: Bool) -> String? {
        let keyboard = frames(.keyboard).first
        if isNowhere, type == .elementDetection, keyboard != nil { return "words that iOS's keyboard suggests" }
        // iOS dims what's behind its alert and keeps VoiceOver in the alert. The words there are still in the picture.
        if isNowhere, type == .elementDetection, !frames(.alert).isEmpty { return "behind iOS's alert" }
        if let reason = misreadStep(type, part) { return reason }
        guard let part, type == .contrast || type == .textClipped else { return nil }
        return cover(of: part, keyboard) ?? (type == .contrast ? misreadColor(of: part) : misreadSize(of: part))
    }

    /// While cooking, the steps that aren't current are drawn smaller, and fade at the edges of their list. It also
    /// finds their words in the picture without finding the step they're in. The journey looks for that one.
    private func misreadStep(_ type: XCUIAccessibilityAuditType, _ part: (any XCUIElementSnapshot)?) -> String? {
        guard let steps = parts.first(where: { $0.identifier == "steps" }) else { return nil }
        if type == .textClipped || type == .elementDetection {
            let current = Self.all(in: steps).first(where: \.isSelected)?.frame
            let isElsewhere = part.map { !steps.frame.intersects($0.frame) } ?? false
            let isCurrent = part.map { current?.contains($0.frame) ?? false } ?? false
            if !isElsewhere, !isCurrent { return "a step that isn't current, drawn smaller" }
        }
        guard let part, type == .contrast || type == .textClipped,
              !steps.frame.insetBy(dx: 0, dy: 16).contains(part.frame),
              Self.all(in: steps).contains(where: { $0.label == part.label }) else { return nil }
        return "at the edge of the steps, where they fade"
    }

    /// Text that's covered looks faint or cut off, though people can scroll to it.
    private func cover(of part: any XCUIElementSnapshot, _ keyboard: CGRect?) -> String? {
        let frame = part.frame
        if let keyboard, keyboard.intersects(frame) { return "behind iOS's keyboard" }
        // Not off a side: nobody can scroll there, so that's text that's too wide.
        if frame.minY < window.minY || frame.maxY > window.maxY { return "above or below the screen" }
        if frame.minY < clock { return "behind the clock" }
        let isCovered = named("pinned-bar", touch: frame).contains { bar in
            !Self.all(in: bar).contains { $0.label == part.label }
        }
        return isCovered ? "behind a pinned bar" : nil
    }

    private func misreadColor(of part: any XCUIElementSnapshot) -> String? {
        let bars = frames(.navigationBar) + frames(.tabBar)
        if bars.contains(where: { $0.intersects(part.frame) }) { return "on the glass of iOS's own bars" }
        // It measures the check mark along with a few short words.
        return named("ticked", touch: part.frame).isEmpty ? nil : "beside a check mark"
    }

    private func misreadSize(of part: any XCUIElementSnapshot) -> String? {
        // It measures the space that text would take without its scaleEffect.
        if !named("scaled", touch: part.frame).isEmpty { return "drawn smaller on purpose" }
        return isWholeTitle(part) ? "iOS's own title, with room to spare" : nil
    }

    /// The lowest that iOS lets a screen begin. A bar begins right below the clock.
    private var clock: CGFloat {
        frames(.navigationBar).map(\.minY).min() ?? (UIDevice.current.userInterfaceIdiom == .pad ? 24 : 44)
    }

    /// iOS calls every title between two buttons cut off. One that really is fills the space between them.
    private func isWholeTitle(_ part: any XCUIElementSnapshot) -> Bool {
        // The dish's name while cooking is our own, in two lines, so it needn't fill that space.
        if parts.contains(where: { $0.identifier == "steps" }) { return false }
        guard let bar = parts.first(where: { $0.elementType == .navigationBar && $0.frame.contains(part.frame) }),
              part.elementType == .staticText, part.label == bar.identifier else { return false }
        let buttons = Self.all(in: bar).filter { $0.elementType == .button }.map(\.frame)
        let left = buttons.map(\.maxX).filter { $0 <= part.frame.minX }.max() ?? bar.frame.minX
        let right = buttons.map(\.minX).filter { $0 >= part.frame.maxX }.min() ?? bar.frame.maxX
        return max(part.frame.minX - left, right - part.frame.maxX) > 20
    }
}
