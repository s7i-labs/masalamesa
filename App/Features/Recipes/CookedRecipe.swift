import Foundation
import SwiftData

/// How often someone finished a recipe, and when they last did.
/// After a release, never rename or remove a property, or change what its values mean. New ones need a default.
@Model
final class CookedRecipe {
    /// The recipe's `id`.
    var recipeID: String = ""
    var times: Int = 0
    var lastAt: Date = Date.distantPast

    init(recipeID: String, times: Int, lastAt: Date) {
        self.recipeID = recipeID
        self.times = times
        self.lastAt = lastAt
    }

    func line(_ calendar: Calendar) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted)
        style.timeZone = calendar.timeZone
        let day = lastAt.formatted(style)
        if times == 1 { return String(localized: .Recipes.cookedOnce(day: day)) }
        return String(localized: .Recipes.cookedOften(count: times, day: day))
    }
}

extension AppModel {
    /// Saved along with whatever else finishing changes.
    func countCooking(_ id: String, in context: ModelContext) throws {
        let saved = try context.fetch(FetchDescriptor<CookedRecipe>(predicate: #Predicate { $0.recipeID == id })).first
        let cooked = saved ?? CookedRecipe(recipeID: id, times: 0, lastAt: world.now())
        context.insert(cooked)
        cooked.times += 1
        cooked.lastAt = world.now()
    }
}
