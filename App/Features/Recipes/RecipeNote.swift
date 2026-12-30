import Foundation
import SwiftData

/// What someone wants to remember about a recipe, such as "less chile for the kids". It stays until they clear it.
/// After a release, never rename or remove a property, or change what its values mean. New ones need a default.
@Model
final class RecipeNote {
    /// The recipe's `id`.
    var recipeID: String = ""
    var text: String = ""
    var changedAt: Date = Date.distantPast

    init(recipeID: String, text: String) {
        self.recipeID = recipeID
        self.text = text
    }
}

extension AppModel {
    /// An empty one is gone. False if it couldn't be saved.
    func setNote(_ text: String, of recipe: Recipe, in context: ModelContext) -> Bool {
        let id = recipe.id
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let saved = try context.fetch(FetchDescriptor<RecipeNote>(predicate: #Predicate { $0.recipeID == id }))
            if text.isEmpty {
                saved.forEach(context.delete)
            } else {
                let note = saved.first ?? RecipeNote(recipeID: id, text: text)
                context.insert(note)
                note.text = text
                note.changedAt = world.now()
            }
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        return save(context)
    }
}
