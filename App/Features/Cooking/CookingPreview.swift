#if DEBUG
    import SwiftData
    import SwiftUI

    extension CookingFeature {
        private static let sampleID = "masala-mac-and-cheese"

        var scenes: [PreviewScene] {
            [
                PreviewScene(
                    name: "cooking", hasSample: false, prepare: { Self.start($0, swipes: "") }, view: Self.view
                ),
                PreviewScene(name: "cooking-timer", prepare: { Self.start($0, swipes: "ldddd") }, view: Self.view),
                PreviewScene(
                    name: "cooking-finished", hasSample: false, prepare: { Self.start($0, swipes: "dddddddd") },
                    view: Self.view
                ),
            ]
        }

        private static func start(_ app: AppModel, swipes: String) {
            guard let context = app.store?.mainContext, let recipe = RecipeBook.recipe(sampleID) else { return }
            try? context.delete(model: CookingSession.self) // swiftlint:disable:this silent_failure - only in pictures
            let session = CookingSession(recipeID: recipe.id, stepCount: recipe.steps.count, startedAt: app.world.now())
            session.swipes = swipes
            context.insert(session)
            _ = app.save(context)
        }

        private static func view(_: AppModel) -> AnyView {
            guard let recipe = RecipeBook.recipe(sampleID) else { return AnyView(EmptyView()) }
            return AnyView(CookingView(recipe: recipe))
        }

        func addSample(to context: ModelContext) {
            guard let recipe = RecipeBook.recipe(Self.sampleID) else { return }
            context.insert(CookingSession(
                recipeID: recipe.id, stepCount: recipe.steps.count, startedAt: World.isolated().now()
            ))
        }
    }
#endif
