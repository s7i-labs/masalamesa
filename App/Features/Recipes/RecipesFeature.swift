import SwiftData
import SwiftUI

/// The recipes and the ones people love. The recipes themselves are files: see docs/recipes.md.
struct RecipesFeature: FeatureParts {
    nonisolated var saved: [SavedKind] {
        [SavedKind(Favorite.self, title: .Recipes.favorites, sort: [SortDescriptor(\.recipeID)]) {
            RecipeBook.recipe($0.recipeID)?.title ?? $0.recipeID
        }, SavedKind(Gathering.self, title: .Recipes.gathering, sort: [SortDescriptor(\.recipeID)]) {
            let title = RecipeBook.recipe($0.recipeID)?.title ?? $0.recipeID
            let batch = Batch(rawValue: $0.halves) ?? .whole
            return ([title, batch.label] + $0.names.sorted()).joined(separator: ", ")
        }, SavedKind(RecipeNote.self, title: .Recipes.noteKind, sort: [SortDescriptor(\.recipeID)]) {
            "\(RecipeBook.recipe($0.recipeID)?.title ?? $0.recipeID): \($0.text)"
        }, SavedKind(CookedRecipe.self, title: .Recipes.cookedKind, sort: [SortDescriptor(\.lastAt)]) {
            "\(RecipeBook.recipe($0.recipeID)?.title ?? $0.recipeID): \($0.line(.current))"
        }]
    }

    /// At first as the iPhone's region measures.
    static let isMetric = Setting(
        key: "metric", usual: Locale.current.measurementSystem != .us, label: .Recipes.units,
        describe: { String(localized: $0 ? .Recipes.unitsMetric : .Recipes.unitsWritten) }
    )

    var settings: [any AnySetting] {
        [Self.isMetric]
    }

    func settingsRows(_: AppModel) -> AnyView {
        AnyView(UnitsRow())
    }

    var tab: FeatureTab? {
        FeatureTab(title: .Recipes.title, symbol: "book.closed", view: AnyView(RecipesView()))
    }

    func start(_ app: AppModel) {
        RecipeBook.bundled.problems.forEach { app.world.record(.failed(.readRecipes, $0)) }
        RecipeBook.current.open(app)
    }

    func wrap(_ content: AnyView, _ app: AppModel) -> AnyView {
        AnyView(RecipeUpdates(content: content, app: app))
    }
}

private struct UnitsRow: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let settings = app.settings
        let choice = Binding { settings[RecipesFeature.isMetric] } set: { settings[RecipesFeature.isMetric] = $0 }
        Section {
            Picker(.Recipes.units, selection: choice) {
                Text(.Recipes.unitsWritten).tag(false)
                Text(.Recipes.unitsMetric).tag(true)
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } header: {
            Text(.Recipes.units).foregroundStyle(.inkSoft)
        } footer: {
            Text(.Recipes.unitsNote).foregroundStyle(.inkSoft)
        }
    }
}

extension AppModel {
    var units: Units {
        settings[RecipesFeature.isMetric] ? .metric : .asWritten
    }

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
