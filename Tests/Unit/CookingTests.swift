import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

struct CookingDeckTests {
    @Test func laterComesBackBeforeTheCooking() {
        var deck = CookingDeck(prep: 3, cook: 2)
        deck.swipe(.later)
        #expect(deck.waiting == [1, 2, 0, 3, 4])
        deck.swipe(.done)
        deck.swipe(.done)
        // The last of the prep, and there's nothing to put it behind.
        #expect(deck.current == 0 && !deck.canPutOff)
        deck.swipe(.later)
        #expect(deck.current == 0)
    }

    @Test func cookingStaysInOrder() {
        var deck = CookingDeck(prep: 0, cook: 3)
        deck.swipe(.later)
        #expect(deck.waiting == [0, 1, 2])
        #expect(deck.swipes.isEmpty)
    }

    @Test func undoingIsAsIfItNeverHappened() {
        for swipes in ["", "d", "l", "ldl", "dddd"] {
            let before = CookingDeck(prep: 3, cook: 2, saved: swipes)
            var after = before
            after.swipe(.done)
            after.undo()
            #expect(after == before)
        }
        var none = CookingDeck(prep: 1, cook: 1)
        none.undo()
        #expect(none.waiting == [0, 1])
    }

    @Test func nonsenseThatWasSavedDoesNoHarm() {
        let deck = CookingDeck(prep: 1, cook: 1, saved: "x?dddddd")
        #expect(deck.current == nil && deck.doneCount == 2)
    }

    @Test func aCardNeedsAPushToLeave() {
        func swipe(_ moved: Double, _ heading: Double, _ canPutOff: Bool = true) -> Swipe? {
            CardDrag.swipe(moved: moved, heading: heading, width: 300, canPutOff: canPutOff)
        }
        #expect(swipe(40, 60) == nil)
        #expect(swipe(120, 120) == .done)
        #expect(swipe(40, 400) == .done)
        #expect(swipe(-120, -120) == .later)
        #expect(swipe(-120, -120, false) == nil)
        // Pulled back at the end.
        #expect(swipe(40, -300) == nil)
    }
}

struct CookingFeatureTests {
    private let recorder = Recorder()

    private func start(_ app: AppModel) throws -> (Recipe, CookingSession) {
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        #expect(try app.startCooking(recipe, in: app.context()))
        return try (recipe, #require(app.context().fetch(FetchDescriptor<CookingSession>()).first))
    }

    @Test func finishingAStepStartsItsTimerAndUndoingStopsIt() throws {
        let app = AppModel.test(recorder)
        let (recipe, session) = try start(app)
        let context = try app.context()
        for _ in recipe.prep { #expect(app.swipe(.done, recipe, session, in: context)) }
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 0)

        #expect(app.swipe(.done, recipe, session, in: context))
        let timer = try #require(context.fetch(FetchDescriptor<KitchenTimer>()).first)
        #expect(timer.name == "Macaroni")
        #expect(timer.end == app.world.now().addingTimeInterval(7 * 60))
        #expect(recorder.events.contains(.timerStarted(minutes: 7)))

        // Undoing a later swipe leaves it alone.
        #expect(app.swipe(.done, recipe, session, in: context))
        #expect(app.undoSwipe(recipe, session, in: context))
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 1)
        #expect(app.undoSwipe(recipe, session, in: context))
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 0)
        #expect(session.swipes == "ddd")
    }

    @Test func puttingAStepOffStartsNoTimer() throws {
        let app = AppModel.test()
        let recipe = try #require(RecipeBook.recipe("chicken-tikka-quesadillas"))
        let context = try app.context()
        #expect(app.startCooking(recipe, in: context))
        let session = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        for _ in recipe.prep { #expect(app.swipe(.later, recipe, session, in: context)) }
        #expect(session.swipes == "lll" && recipe.prep.contains { $0.timer != nil })
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 0)
    }

    @Test func startingAgainGoesOnWhereTheyWere() throws {
        let app = AppModel.test()
        let (recipe, session) = try start(app)
        let context = try app.context()
        #expect(app.swipe(.done, recipe, session, in: context))
        #expect(app.startCooking(recipe, in: context))
        #expect(try context.fetch(FetchDescriptor<CookingSession>()).map(\.swipes) == ["d"])
        // An update gave the recipe other steps.
        session.stepCount += 1
        #expect(CookingDeck(recipe, session).current == 0)
    }

    @Test func theHeartGoesOnAndOff() throws {
        let app = AppModel.test()
        let context = try app.context()
        let recipe = try #require(RecipeBook.recipes.first)
        #expect(app.toggleFavorite(recipe, in: context))
        #expect(try #require(app.savedCopy()).text.contains("Favorites\n\n\(recipe.title)"))
        #expect(app.toggleFavorite(recipe, in: context))
        #expect(try context.fetchCount(FetchDescriptor<Favorite>()) == 0)
    }
}
