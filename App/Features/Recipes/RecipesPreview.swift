#if DEBUG
    import SwiftData
    import SwiftUI

    extension RecipesFeature {
        var scenes: [PreviewScene] {
            [
                PreviewScene(name: "recipes") { _ in AnyView(TabsView()) },
                PreviewScene(name: "recipes-no-favorites", hasSample: false) { _ in
                    AnyView(RecipesView(choice: .favorites))
                },
                PreviewScene(name: "recipes-refresh-failed", hasSample: false) { _ in
                    AnyView(RecipesView(refreshed: .failed))
                },
                PreviewScene(name: "recipe-gone", hasSample: false) { _ in AnyView(RecipesView(path: ["gone"])) },
                PreviewScene(name: "recipe", hasSample: false) { _ in AnyView(NavigationStack { Self.detail }) },
                PreviewScene(name: "recipe-here", prepare: Self.start) { _ in
                    AnyView(NavigationStack { Self.detail })
                },
                PreviewScene(name: "recipe-half", hasSample: false, prepare: Self.gather) { _ in
                    AnyView(NavigationStack { Self.detail })
                },
                PreviewScene(name: "recipe-ingredients", hasSample: false) { _ in Self.sheet },
                PreviewScene(name: "recipe-note", hasSample: false, prepare: Self.note) { _ in
                    AnyView(NavigationStack { Self.detail })
                },
                PreviewScene(name: "recipe-note-write", hasSample: false) { _ in Self.noteSheet },
                PreviewScene(
                    name: "recipe-metric", hasSample: false, prepare: { $0.settings[Self.isMetric] = true },
                    view: { _ in AnyView(NavigationStack { Self.detail }) }
                ),
                PreviewScene(name: "recipe-ready", hasSample: false) { _ in AnyView(ReadySheet(ready: .wholeCut)) },
            ]
        }

        @ViewBuilder private static var detail: some View {
            if let recipe = RecipeBook.recipe("paneer-tikka-tacos") { RecipeDetailView(recipe: recipe) }
        }

        private static var sheet: AnyView {
            guard let recipe = RecipeBook.recipe("paneer-tikka-tacos") else { return AnyView(EmptyView()) }
            return AnyView(IngredientSheet(recipe: recipe, gathering: nil))
        }

        private static var noteSheet: AnyView {
            guard let recipe = RecipeBook.recipe("paneer-tikka-tacos") else { return AnyView(EmptyView()) }
            return AnyView(NoteSheet(recipe: recipe, saved: ""))
        }

        private static func note(_ app: AppModel) {
            guard let context = app.store?.mainContext, let recipe = RecipeBook.recipe("paneer-tikka-tacos")
            else { return }
            context.insert(CookedRecipe(recipeID: recipe.id, times: 3, lastAt: app.world.now()))
            _ = app.setNote("Half the chile for the kids. Warm the tortillas first.", of: recipe, in: context)
        }

        /// On the step after the marinade, with that still running.
        private static func start(_ app: AppModel) {
            guard let context = app.store?.mainContext, let recipe = RecipeBook.recipe("paneer-tikka-tacos")
            else { return }
            let session = CookingSession(recipeID: recipe.id, stepCount: recipe.steps.count, startedAt: app.world.now())
            context.insert(session)
            _ = app.go(to: 2, recipe, session, in: context)
        }

        /// Half of it, with the first two on the counter.
        private static func gather(_ app: AppModel) {
            guard let context = app.store?.mainContext, let recipe = RecipeBook.recipe("paneer-tikka-tacos")
            else { return }
            _ = app.setBatch(.half, of: recipe, in: context)
            for ingredient in recipe.ingredients.prefix(2) { _ = app.tick(ingredient, of: recipe, in: context) }
        }

        func addSample(to context: ModelContext) {
            context.insert(Favorite(recipeID: "paneer-tikka-tacos"))
            context.insert(Gathering(recipeID: "rajma-chili"))
            context.insert(CookedRecipe(recipeID: "rajma-chili", times: 2, lastAt: World.isolated().now()))
            context.insert(RecipeNote(recipeID: "rajma-chili", text: "Soak the beans the night before."))
        }
    }
#endif
