import SwiftData
import SwiftUI

/// The recipes and the ones people love. The recipes themselves are files: see docs/recipes.md.
struct RecipesFeature: FeatureParts {
    nonisolated var saved: [SavedKind] {
        [SavedKind(Favorite.self, title: .Recipes.favorites, sort: [SortDescriptor(\.recipeID)]) {
            RecipeBook.recipe($0.recipeID)?.title ?? $0.recipeID
        }]
    }

    var tab: FeatureTab? {
        FeatureTab(title: .Recipes.title, symbol: "book.closed", view: AnyView(RecipesView()))
    }

    func start(_ app: AppModel) {
        RecipeBook.shared.problems.forEach { app.world.record(.failed(.readRecipes, $0)) }
    }
}

extension AppModel {
    /// Adds the heart, or takes it off. False if it couldn't be saved.
    func toggleFavorite(_ recipe: Recipe, in context: ModelContext) -> Bool {
        do {
            let id = recipe.id
            let found = try context.fetch(FetchDescriptor<Favorite>(predicate: #Predicate { $0.recipeID == id }))
            if found.isEmpty { context.insert(Favorite(recipeID: id)) } else { found.forEach(context.delete) }
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        return save(context)
    }
}
