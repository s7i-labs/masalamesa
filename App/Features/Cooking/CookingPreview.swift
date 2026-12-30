#if DEBUG
    import SwiftData
    import SwiftUI

    extension CookingFeature {
        private static let sampleID = "masala-mac-and-cheese"
        private static let meatID = "chicken-tikka-quesadillas"

        var scenes: [PreviewScene] {
            [
                PreviewScene(
                    name: "cooking", hasSample: false, prepare: { Self.start($0, swipes: "") }, view: Self.view
                ),
                PreviewScene(
                    name: "cooking-metric", hasSample: false,
                    prepare: { app in
                        Self.start(app, swipes: "dd")
                        app.settings[RecipesFeature.isMetric] = true
                    }, view: Self.view
                ),
                PreviewScene(name: "cooking-timer", prepare: { Self.start($0, swipes: "dddd") }, view: Self.view),
                PreviewScene(name: "cooking-cannot-ring", prepare: Self.refuse, view: Self.view),
                PreviewScene(
                    name: "cooking-two", hasSample: false, prepare: Self.cookTwo, view: { _ in Self.view(Self.meatID) }
                ),
                PreviewScene(
                    name: "cooking-meat",
                    prepare: { Self.start($0, swipes: "dddd", id: Self.meatID) }, view: { _ in Self.view(Self.meatID) }
                ),
                PreviewScene(
                    name: "cooking-waiting", hasSample: false,
                    prepare: { Self.start($0, swipes: "dddddd", waits: true) }, view: Self.view
                ),
                PreviewScene(
                    name: "cooking-again", hasSample: false, prepare: { Self.start($0, swipes: "ddddb") },
                    view: Self.view
                ),
                PreviewScene(
                    name: "cooking-ahead", hasSample: false,
                    prepare: { Self.start($0, swipes: "dddddd", waits: true) },
                    view: { _ in Self.view(Self.sampleID, ahead: 7) }
                ),
                PreviewScene(
                    name: "cooking-almost", hasSample: false, prepare: Self.bake, view: Self.view
                ),
                PreviewScene(
                    name: "cooking-ingredients", hasSample: false, prepare: { Self.start($0, swipes: "dd") },
                    view: { app in AnyView(Self.sheet(app)) }
                ),
                PreviewScene(
                    name: "cooking-finished", hasSample: false, prepare: { Self.start($0, swipes: "dddddddd") },
                    view: Self.view
                ),
            ]
        }

        private static func start(_ app: AppModel, swipes: String, id: String = sampleID, waits: Bool = false) {
            guard let context = app.store?.mainContext, let recipe = RecipeBook.recipe(id) else { return }
            try? context.delete(model: CookingSession.self) // swiftlint:disable:this silent_failure - only in pictures
            let session = CookingSession(recipeID: recipe.id, stepCount: recipe.steps.count, startedAt: app.world.now())
            session.swipes = swipes
            context.insert(session)
            if waits {
                let end = app.world.now().addingTimeInterval(6 * 60 + 6)
                context.insert(KitchenTimer(name: "Macaroni", end: end, source: KitchenTimer.source(id, step: 3)))
            }
            _ = app.save(context)
        }

        private static func bake(_ app: AppModel) {
            start(app, swipes: "dddddddd")
            guard let context = app.store?.mainContext else { return }
            let end = app.world.now().addingTimeInterval(18 * 60)
            context.insert(KitchenTimer(name: "Bake", end: end, source: KitchenTimer.source(sampleID, step: 7)))
            _ = app.save(context)
        }

        @ViewBuilder private static func sheet(_: AppModel) -> some View {
            if let recipe = RecipeBook.recipe(sampleID) { IngredientSheet(recipe: recipe, gathering: nil) }
        }

        /// Two marinades, of two dishes.
        private static func cookTwo(_ app: AppModel) {
            start(app, swipes: "d", id: meatID)
            guard let context = app.store?.mainContext else { return }
            // Both are being cooked, so the name at the top is a menu.
            if let other = RecipeBook.recipe("paneer-tikka-tacos") {
                let earlier = app.world.now().addingTimeInterval(-60)
                context.insert(CookingSession(recipeID: other.id, stepCount: other.steps.count, startedAt: earlier))
            }
            for (id, minutes) in [(meatID, 12.0), ("paneer-tikka-tacos", 9)] {
                let end = app.world.now().addingTimeInterval(minutes * 60)
                context.insert(KitchenTimer(name: "Marinade", end: end, source: KitchenTimer.source(id, step: 0)))
            }
            _ = app.save(context)
        }

        /// Rice has been done for a while, beside the sample's two timers.
        private static func refuse(_ app: AppModel) {
            start(app, swipes: "ddd")
            (app.world.alarms as? PretendAlarms)?.answer = .refused
            guard let context = app.store?.mainContext else { return }
            context.insert(KitchenTimer(name: "Rice", end: app.world.now().addingTimeInterval(-4 * 60 - 5)))
            _ = app.save(context)
        }

        private static func view(_: AppModel) -> AnyView {
            view(sampleID)
        }

        private static func view(_ id: String, ahead: Int? = nil) -> AnyView {
            guard let recipe = RecipeBook.recipe(id) else { return AnyView(EmptyView()) }
            return AnyView(CookingView(recipe: recipe, ahead: ahead))
        }

        func addSample(to context: ModelContext) {
            guard let recipe = RecipeBook.recipe(Self.sampleID) else { return }
            context.insert(CookingSession(
                recipeID: recipe.id, stepCount: recipe.steps.count, startedAt: World.isolated().now()
            ))
        }
    }
#endif
