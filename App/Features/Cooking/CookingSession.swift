import Foundation
import SwiftData

/// How far someone is with a recipe. Gone once they finish it.
/// After a release, never rename or remove a property, or change what its values mean. New ones need a default.
@Model
final class CookingSession {
    /// The recipe's `id`.
    var recipeID: String = ""
    /// `CookingPlace.saved`.
    var swipes: String = ""
    /// How many steps the recipe had. If an update changes that, they start it again.
    var stepCount: Int = 0
    var startedAt: Date = Date.distantPast
    /// Until when the app opens on the steps again, after it was quit or ran out of memory. In the past once they
    /// close the steps.
    var openUntil: Date = Date.distantPast
    /// When they last went to a step, or when the timers that started then are done.
    var usedAt: Date = Date.distantPast

    /// When its steps were last put on the screen.
    var openedAt: Date = Date.distantPast

    init(recipeID: String, stepCount: Int, startedAt: Date) {
        self.recipeID = recipeID
        self.stepCount = stepCount
        self.startedAt = startedAt
    }

    /// Nobody finished it. Last week's dinner isn't still cooking.
    func isOld(now: Date) -> Bool {
        now.timeIntervalSince(max(startedAt, usedAt)) > 24 * 3600
    }
}
