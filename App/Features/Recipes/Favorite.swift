import SwiftData

/// After a release, never rename or remove a property, or change what its values mean. New ones need a default.
@Model
final class Favorite {
    /// The recipe's `id`.
    var recipeID: String = ""

    init(recipeID: String) {
        self.recipeID = recipeID
    }
}
