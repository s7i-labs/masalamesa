import Foundation
import SwiftData

/// How far someone is with a recipe. Gone once they finish it.
/// After a release, never rename or remove a property, or change what its values mean. New ones need a default.
@Model
final class CookingSession {
    /// The recipe's `id`.
    var recipeID: String = ""
    /// `CookingDeck.saved`.
    var swipes: String = ""
    /// How many steps the recipe had. If an update changes that, they start it again.
    var stepCount: Int = 0
    var startedAt: Date = Date.distantPast

    init(recipeID: String, stepCount: Int, startedAt: Date) {
        self.recipeID = recipeID
        self.stepCount = stepCount
        self.startedAt = startedAt
    }
}
