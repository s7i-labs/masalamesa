#if DEBUG
    import SwiftData
    import SwiftUI

    extension RecipesFeature {
        var scenes: [PreviewScene] {
            [
                PreviewScene(name: "recipes") { _ in AnyView(TabsView()) },
                PreviewScene(name: "recipes-no-favorites", hasSample: false) { _ in
                    AnyView(RecipesView(showsFavorites: true))
                },
                PreviewScene(name: "recipe", hasSample: false) { _ in AnyView(NavigationStack { Self.detail }) },
                PreviewScene(name: "recipe-ready", hasSample: false) { _ in AnyView(ReadySheet(ready: .wholeCut)) },
            ]
        }

        @ViewBuilder private static var detail: some View {
            if let recipe = RecipeBook.recipe("paneer-tikka-tacos") { RecipeDetailView(recipe: recipe) }
        }

        func addSample(to context: ModelContext) {
            context.insert(Favorite(recipeID: "paneer-tikka-tacos"))
        }
    }
#endif
