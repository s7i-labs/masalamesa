import Foundation
import SwiftData

/// What someone has got out for a recipe, and how much of it they make. Gone once they finish it.
/// After a release, never rename or remove a property, or change what its values mean. New ones need a default.
@Model
final class Gathering {
    /// The recipe's `id`.
    var recipeID: String = ""
    /// `Batch`: how many halves of the recipe.
    var halves: Int = 2
    /// The names of the ingredients that are ticked off, one on each line.
    var ticked: String = ""
    var changedAt: Date = Date.distantPast

    init(recipeID: String) {
        self.recipeID = recipeID
    }

    var names: Set<String> {
        get { Set(ticked.split(separator: "\n").map(String.init)) }
        set { ticked = newValue.sorted().joined(separator: "\n") }
    }

    /// Last week's ticks would say that the butter is out. Those of a recipe that's being cooked stay.
    func isOld(isCooking: Bool, now: Date) -> Bool {
        !isCooking && now.timeIntervalSince(changedAt) > 24 * 3600
    }

    /// How much they make stays longer than the ticks: many shop for three times the recipe days before the party.
    func isForgotten(isCooking: Bool, now: Date) -> Bool {
        !isCooking && now.timeIntervalSince(changedAt) > 7 * 24 * 3600
    }
}

extension Recipe {
    func batch(_ gathering: Gathering?) -> Batch {
        let batch = gathering.flatMap { Batch(rawValue: $0.halves) } ?? .whole
        return Batch.choices(serves: serves).contains(batch) ? batch : .whole
    }
}

extension AppModel {
    /// False if it couldn't be saved.
    func setBatch(_ batch: Batch, of recipe: Recipe, in context: ModelContext) -> Bool {
        change(recipe, in: context) { $0.halves = batch.rawValue }
    }

    /// Ticks it off, or takes the tick back.
    func tick(_ ingredient: Recipe.Ingredient, of recipe: Recipe, in context: ModelContext) -> Bool {
        change(recipe, in: context) { $0.names.formSymmetricDifference([ingredient.name]) }
    }

    private func change(_ recipe: Recipe, in context: ModelContext, _ change: (Gathering) -> Void) -> Bool {
        let id = recipe.id
        do {
            let sessions = FetchDescriptor<CookingSession>(predicate: #Predicate { $0.recipeID == id })
            let isCooking = try context.fetch(sessions).contains { !$0.isOld(now: world.now()) }
            if !isCooking { try removeOldTicks(id, in: context) }
            let saved = try context.fetch(FetchDescriptor<Gathering>(predicate: #Predicate { $0.recipeID == id }))
            let gathering = saved.first { !$0.isDeleted } ?? Gathering(recipeID: id)
            context.insert(gathering)
            change(gathering)
            gathering.changedAt = world.now()
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        return save(context)
    }

    /// Before the recipe is started, as they stay while it's being cooked.
    func removeOldTicks(_ id: String, in context: ModelContext) throws {
        try context.fetch(FetchDescriptor<Gathering>(predicate: #Predicate { $0.recipeID == id }))
            .forEach {
                if $0.isForgotten(isCooking: false, now: world.now()) {
                    context.delete($0)
                } else if $0.isOld(isCooking: false, now: world.now()) {
                    $0.names = []
                }
            }
    }

    /// Counts it, and deletes the ticks, so that the next time starts with none. False if it couldn't be saved.
    func finish(_ session: CookingSession, in context: ModelContext) -> Bool {
        let id = session.recipeID
        do {
            try context.fetch(FetchDescriptor<Gathering>(predicate: #Predicate { $0.recipeID == id }))
                .forEach(context.delete)
            try countCooking(id, in: context)
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        context.delete(session)
        return save(context)
    }
}
