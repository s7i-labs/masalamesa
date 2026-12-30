import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

struct GatheringTests {
    private let app = AppModel.test()

    private func start() throws -> (ModelContext, Recipe) {
        try (app.context(), #require(RecipeBook.recipe("rajma-chili")))
    }

    @Test func ticksAndTheBatchAreKeptUntilTheRecipeIsFinished() throws {
        let (context, recipe) = try start()
        let (beans, onion) = (recipe.ingredients[0], recipe.ingredients[2])
        #expect(app.setBatch(.double, of: recipe, in: context))
        for ingredient in [beans, onion, beans] { #expect(app.tick(ingredient, of: recipe, in: context)) }
        let saved = try #require(context.fetch(FetchDescriptor<Gathering>()).first)
        // Ticked twice is not ticked.
        #expect(saved.names == [onion.name] && recipe.batch(saved) == .double)

        #expect(app.startCooking(recipe, in: context))
        let session = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        #expect(app.finish(session, in: context))
        #expect(app.startCooking(recipe, in: context))
        let second = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        #expect(app.finish(second, in: context))
        let cooked = try context.fetch(FetchDescriptor<CookedRecipe>())
        #expect(cooked.map(\.times) == [2] && cooked.first?.lastAt == app.world.now())
        #expect(try context.fetchCount(FetchDescriptor<Gathering>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<CookingSession>()) == 0)
    }

    @Test func yesterdaysTicksAreGoneUnlessItIsStillCooking() throws {
        let (context, recipe) = try start()
        let old = Gathering(recipeID: recipe.id)
        old.names = ["garlic"]
        old.changedAt = app.world.now().addingTimeInterval(-25 * 3600)
        context.insert(old)
        #expect(old.isOld(isCooking: false, now: app.world.now()))
        #expect(!old.isOld(isCooking: true, now: app.world.now()))
        old.halves = Batch.triple.rawValue
        #expect(app.startCooking(recipe, in: context))
        // Shopping for three times the recipe the day before must not end in a single one.
        let kept = try #require(context.fetch(FetchDescriptor<Gathering>()).first)
        #expect(kept.names.isEmpty && recipe.batch(kept) == .triple)
    }

    @Test func aWeekLaterTheBatchIsForgottenToo() throws {
        let (context, recipe) = try start()
        let old = Gathering(recipeID: recipe.id)
        old.halves = Batch.triple.rawValue
        old.changedAt = app.world.now().addingTimeInterval(-8 * 24 * 3600)
        context.insert(old)
        #expect(app.startCooking(recipe, in: context))
        #expect(try context.fetchCount(FetchDescriptor<Gathering>()) == 0)
    }

    @Test func aTickAfterYesterdaysStartsANewList() throws {
        let (context, recipe) = try start()
        let old = Gathering(recipeID: recipe.id)
        old.names = ["garlic"]
        old.changedAt = app.world.now().addingTimeInterval(-25 * 3600)
        context.insert(old)
        #expect(app.tick(recipe.ingredients[0], of: recipe, in: context))
        let saved = try context.fetch(FetchDescriptor<Gathering>())
        #expect(saved.map(\.names) == [[recipe.ingredients[0].name]])
    }

    @Test func aBatchThatMakesNoSenseIsTheWholeRecipe() throws {
        let (_, recipe) = try start()
        let gathering = Gathering(recipeID: recipe.id)
        gathering.halves = 7
        #expect(recipe.batch(gathering) == .whole && recipe.batch(nil) == .whole)
    }

    @Test func theShoppingListHasWhatIsNotTickedYet() throws {
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        let all = recipe.shoppingList(.half, .asWritten, without: [])
        #expect(all.count == recipe.ingredients.count && all.contains("1/2 lb elbow macaroni"))
        let rest = recipe.shoppingList(.whole, .asWritten, without: ["elbow macaroni"])
        #expect(rest.count == all.count - 1 && !rest.contains { $0.contains("macaroni") })
        #expect(recipe.shoppingList(.whole, .asWritten, without: Set(recipe.ingredients.map(\.name))).isEmpty)
    }
}
