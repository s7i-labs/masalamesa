import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

@MainActor
struct StepVoiceTests {
    private let keeper = AlarmKeeper()

    @Test func nextGoesOnReadsTheStepAndStartsItsTimer() async throws {
        let app = AppModel.test()
        let context = try app.context()
        let nothing = String(localized: .Cooking.voiceNothing)
        #expect(await app.nextStepByVoice(in: context, keeper) == nothing && app.stepByVoice(in: context) == nothing)

        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        #expect(app.startCooking(recipe, in: context))
        #expect(app.stepByVoice(in: context) == "Grate the cheddar. 3 cups, or 12 ounces, grated cheddar.")
        for step in 1 ... 3 {
            #expect(await app.nextStepByVoice(in: context, keeper).hasPrefix(recipe.steps[step].text))
        }
        let words = await app.nextStepByVoice(in: context, keeper)
        #expect(words.hasPrefix("I started the Macaroni timer. It won’t ring. Open the app and allow alarms. Melt"))
        #expect(try context.fetch(FetchDescriptor<KitchenTimer>()).map(\.name) == ["Macaroni"])
        // Nobody would see iOS's question, so it isn't asked, and Siri says what that means.
        #expect((app.world.alarms as? PretendAlarms)?.timesAsked == 0)
    }

    /// The same as the Next button: what waits for a timer isn't cooked before it's done.
    @Test func nextSaysWhatItWaitsFor() async throws {
        let app = AppModel.test()
        let context = try app.context()
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        #expect(app.startCooking(recipe, in: context))
        let session = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        #expect(app.go(to: 6, recipe, session, in: context))
        #expect(await app.nextStepByVoice(in: context, keeper) == "Not yet. Macaroni needs 7 minutes more.")
        #expect(CookingPlace(recipe, session).current == 6)
        for timer in try context.fetch(FetchDescriptor<KitchenTimer>()) { #expect(app.stop(timer, in: context)) }
        #expect(await app.nextStepByVoice(in: context, keeper).hasPrefix("Top with breadcrumbs"))
        #expect(await app.nextStepByVoice(in: context, keeper).contains("last step. Bake needs 20 minutes more"))
        for timer in try context.fetch(FetchDescriptor<KitchenTimer>()) { #expect(app.stop(timer, in: context)) }
        #expect(await app.nextStepByVoice(in: context, keeper) == String(localized: .Cooking.voiceDone))
    }

    /// Whoever only reads ahead isn't cooking that yet, so no timer may start. Asking again goes on.
    @Test func whileTheyReadAheadNextGoesBackToTheirStep() async throws {
        let app = AppModel.test()
        let context = try app.context()
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        #expect(app.startCooking(recipe, in: context))
        let session = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        #expect(app.go(to: 3, recipe, session, in: context))
        keeper.readsAhead = recipe.id
        let words = await app.nextStepByVoice(in: context, keeper)
        #expect(words.hasPrefix("You were reading ahead. You’re on step 4. \(recipe.steps[3].text)"))
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 0 && keeper.voiceMoves == 1)
        #expect(CookingPlace(recipe, session).current == 3)
        #expect(await app.nextStepByVoice(in: context, keeper).hasPrefix("I started the Macaroni timer."))
    }

    @Test func unitsAreSaidInFull() {
        #expect(Units.spoken("1 tbsp oil and 2 tsp salt") == "1 tablespoon oil and 2 teaspoons salt")
        #expect(Units.spoken("1/2 lb beef, 1 1/2 lb pork") == "1/2 pound beef, 1 1/2 pounds pork")
        #expect(Units.spoken("1 lime, 340 g paneer") == "1 lime, 340 grams paneer")
    }

    /// With two dishes on, it's the one they looked at last.
    @Test func itReadsTheDishTheyOpenedLast() throws {
        let app = AppModel.test()
        let context = try app.context()
        for id in ["masala-mac-and-cheese", "rajma-chili"] {
            #expect(try app.startCooking(#require(RecipeBook.recipe(id)), in: context))
        }
        let first = try #require(context.fetch(FetchDescriptor<CookingSession>())
            .first { $0.recipeID == "masala-mac-and-cheese" })
        #expect(app.setOpen(true, first, in: context))
        #expect(app.stepByVoice(in: context).hasPrefix("Grate the cheddar"))
        // That one is finished, and the other isn't.
        first.swipes = String(repeating: "d", count: first.stepCount)
        #expect(app.stepByVoice(in: context).hasPrefix("Drain and rinse the beans"))
    }
}
