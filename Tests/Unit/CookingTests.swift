import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

struct CookingPlaceTests {
    @Test func aStepIsFinishedOnce() {
        var place = CookingPlace(total: 3)
        #expect(place.go(to: 1) == 0 ..< 1)
        #expect(place.go(to: 2) == 1 ..< 2)
        // Back to look something up, and on again.
        #expect(place.go(to: 0).isEmpty)
        #expect(place.current == 0 && place.doneCount == 2)
        #expect(place.go(to: 2).isEmpty)
        #expect(place.go(to: 3) == 2 ..< 3)
        // Two quick swipes can stop two pages on.
        var quick = CookingPlace(total: 3)
        #expect(quick.go(to: 2) == 0 ..< 2)
    }

    @Test func thereIsNoStepOutsideTheRecipe() {
        var place = CookingPlace(total: 2)
        _ = place.go(to: -1)
        #expect(place.current == 0)
        _ = place.go(to: 9)
        #expect(place.current == 2 && place.doneCount == 2)
    }

    @Test func theSameStepOpensAgain() {
        for (done, back) in [(0, 0), (2, 2), (3, 1), (5, 5), (5, 0)] {
            var place = CookingPlace(total: 5)
            _ = place.go(to: done)
            _ = place.go(to: back)
            #expect(CookingPlace(total: 5, saved: place.saved) == place)
        }
    }

    /// Build 1 could put a step off, saved as "l". That step must not be left out now.
    @Test func aStepThatWasPutOffComesAgain() {
        #expect(CookingPlace(total: 5, saved: "ldd").current == 0)
        #expect(CookingPlace(total: 5, saved: "dld").current == 1)
        #expect(CookingPlace(total: 2, saved: "x?dd").current == 0)
        #expect(CookingPlace(total: 2, saved: "ddddbbbbbbbb").current == 0)
    }

    /// Nobody comes to the table while it's in the oven.
    @Test func dinnerIsReadyWhenItsLastTimerIsDone() throws {
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        let now = Date(timeIntervalSinceReferenceDate: 0)
        func timer(_ name: String, _ minutes: Double, _ source: String) -> KitchenTimer {
            KitchenTimer(name: name, end: now.addingTimeInterval(minutes * 60), source: source)
        }
        let bake = KitchenTimer.source(recipe.id, step: 7)
        let timers = [
            timer("Sauce", 2, KitchenTimer.source(recipe.id, step: 5)), timer("Bake", 20, bake),
            timer("Look at it", 30, bake + "!"), timer("Rice", 40, ""), timer("Other", 40, "rajma-chili#2"),
        ]
        #expect(recipe.lastTimer(timers, after: now)?.name == "Bake")
        #expect(recipe.lastTimer(timers, after: now.addingTimeInterval(20 * 60)) == nil)
    }

    @Test func lookingAheadFinishesNothing() {
        var place = CookingPlace(total: 8, saved: "dddddd")
        #expect(!place.isAhead)
        place.look(at: 7)
        #expect(place.isAhead && place.current == 7 && place.doneCount == 6)
        // Open the app again, and it's the step the cooking is at.
        #expect(place.saved == "dddddd")
    }

    @Test func twoQuickSwipesStillCookTheStepOnTheWay() {
        // On the chicken's step. The one after it is open, and the next waits for the chicken.
        var place = CookingPlace(total: 7, saved: "ddd")
        #expect(place.move(to: 5, open: 4) == (4, 5))
        #expect(place.move(to: 4, open: 4) == (4, nil))
        #expect(place.move(to: 2, open: 4) == (2, nil))
        // Looking ahead already, so only going back cooks.
        place.look(at: 5)
        #expect(place.move(to: 6, open: 4) == (nil, 6))
        #expect(place.move(to: 3, open: 4) == (3, nil))
    }

    @Test func aStepWaitsOnlyForWhatItNeeds() throws {
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        // Boil the macaroni, melt the butter, simmer the sauce, put it all together.
        #expect(recipe.waiting(at: 4, running: [3]) == .meanwhile(["Macaroni"]))
        #expect(recipe.waiting(at: 6, running: [3, 5]) == .until(["Macaroni", "Sauce"]))
        #expect(recipe.waiting(at: 6, running: [5]) == .until(["Sauce"]))
        #expect(recipe.waiting(at: 6, running: []) == nil)
        // Looking back at the step that started it.
        #expect(recipe.waiting(at: 3, running: [3]) == nil)
    }

    /// The bake once started while the macaroni still boiled.
    @Test func aTimerHoldsUpTheStepThatNeedsIt() throws {
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        // The butter and the sauce can be made meanwhile. Then it's waiting for both.
        #expect(recipe.furthest(from: 4, running: [3]) == 6)
        #expect(recipe.furthest(from: 6, running: [3, 5]) == 6)
        #expect(recipe.furthest(from: 6, running: [5]) == 6)
        #expect(recipe.furthest(from: 6, running: []) == 8)
        // In one go from the start: the timers it would start hold it up too.
        #expect(recipe.furthest(from: 0, running: []) == 6)
        // What they've been past stays open, and so does the end.
        #expect(recipe.furthest(from: 7, running: [3, 5, 7]) == 8)
        #expect(recipe.furthest(from: 8, running: [3]) == 8)
    }
}

struct StepScrollTests {
    /// Three steps that fit on a screen of 400, and one that doesn't.
    private let scroll = StepScroll(
        steps: [0: 0 ... 100, 1: 140 ... 240, 2: 280 ... 880, 3: 920 ... 1020], height: 400
    )

    @Test func theCurrentStepIsInTheMiddle() {
        #expect(scroll.rest(0) == 50 ... 50)
        #expect(scroll.rest(1) == 190 ... 190)
        #expect(scroll.stop(near: 100, from: 0) == 50)
        #expect(scroll.stop(near: 150, from: 0) == 190)
        #expect(scroll.step(at: 225, among: 0 ... 3) == 1)
    }

    /// iOS sometimes asks before it knows the new height, and the step ended up well below the middle.
    @Test func theHeightDoesNotMoveAStepThatFits() {
        var shorter = scroll
        shorter.height = 300
        #expect(shorter.rest(1) == scroll.rest(1))
    }

    @Test func aHardFlickGoesOneStep() {
        #expect(scroll.stop(near: 5000, from: 0) == 190)
        #expect(scroll.stop(near: -5000, from: 3) == 480)
        // Nothing beyond either end.
        #expect(scroll.stop(near: -5000, from: 0) == 50)
        #expect(scroll.stop(near: 5000, from: 3) == 970)
    }

    @Test func aTallStepCanBeReadToItsEnd() {
        #expect(scroll.rest(2) == 480 ... 680)
        #expect(scroll.stop(near: 600, from: 2) == 600)
        #expect(scroll.stop(near: 700, from: 2) == 680)
        #expect(scroll.stop(near: 900, from: 2) == 970)
        // One that only just fits shows whole.
        #expect(StepScroll(steps: [0: 0 ... 390], height: 400).rest(0) == 195 ... 195)
    }

    @Test func theStepsAroundItShow() {
        // The first rests at 50, so 50 to 450 shows.
        #expect(scroll.shows(0, around: 0))
        #expect(scroll.shows(1, around: 0))
        #expect(!scroll.shows(3, around: 0))
        // Before the sizes are known, only the current one.
        #expect(StepScroll().shows(2, around: 2))
        #expect(!StepScroll().shows(1, around: 2))
    }

    @Test func theAnchorIsTheSamePlace() {
        // As much room above it as below.
        #expect(scroll.anchor(0) == 0.5)
        #expect(scroll.anchor(2) == 0)
    }

    @Test func aSwipePastTheLastOpenStepSpringsBack() {
        #expect(scroll.stop(near: 5000, from: 0, last: 0) == scroll.stop(near: 0, from: 0))
        #expect(scroll.stop(near: 5000, from: 0, last: 1) == scroll.rest(1)?.lowerBound)
    }

    @Test func nothingIsKnownBeforeTheStepsAreDrawn() {
        #expect(StepScroll().stop(near: 10, from: 0) == nil)
    }
}

struct CookingFeatureTests {
    private let recorder = Recorder()

    private func start(_ app: AppModel) throws -> (Recipe, CookingSession) {
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        #expect(try app.startCooking(recipe, in: app.context()))
        return try (recipe, #require(app.context().fetch(FetchDescriptor<CookingSession>()).first))
    }

    @Test func goingOnStartsTheTimerOnce() throws {
        let app = AppModel.test(recorder)
        let (recipe, session) = try start(app)
        let context = try app.context()
        let boil = recipe.prep.count
        #expect(app.go(to: boil, recipe, session, in: context))
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 0)

        #expect(app.go(to: boil + 1, recipe, session, in: context))
        let timer = try #require(context.fetch(FetchDescriptor<KitchenTimer>()).first)
        #expect(timer.name == "Macaroni")
        #expect(timer.end == app.world.now().addingTimeInterval(7 * 60))
        #expect(recorder.events.contains(.timerStarted(minutes: 7)))

        // Looking something up neither stops it nor starts another.
        #expect(app.go(to: 0, recipe, session, in: context))
        #expect(app.go(to: boil + 1, recipe, session, in: context))
        #expect(try context.fetch(FetchDescriptor<KitchenTimer>()) == [timer])
    }

    @Test func aReminderComesPartwayAndGoesWithItsTimer() throws {
        let app = AppModel.test()
        let (recipe, session) = try start(app)
        let context = try app.context()
        session.swipes = String(repeating: "d", count: recipe.steps.count - 1)
        #expect(app.go(to: recipe.steps.count, recipe, session, in: context))
        let timers = try context.fetch(FetchDescriptor<KitchenTimer>(sortBy: [SortDescriptor(\.end)]))
        #expect(timers.map(\.name) == ["Check on the bake", "Bake"])
        #expect(timers.map(\.isReminder) == [true, false])
        #expect(timers.map { $0.end.timeIntervalSince(app.world.now()) } == [900, 1200])
        #expect(app.stop(timers[1], in: context))
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 0)
    }

    @Test func theBakeCannotStartBeforeTheMacaroniIsDone() throws {
        let app = AppModel.test()
        let (recipe, session) = try start(app)
        let context = try app.context()
        for _ in 0 ..< 10 {
            let place = CookingPlace(recipe, session)
            #expect(app.go(to: place.current + 1, recipe, session, in: context))
        }
        #expect(CookingPlace(recipe, session).current == 6)
        var timers = try context.fetch(FetchDescriptor<KitchenTimer>(sortBy: [SortDescriptor(\.end)]))
        #expect(timers.map(\.name) == ["Sauce", "Macaroni"])
        // It was ready sooner, so they cancel the timers.
        for timer in timers { #expect(app.stop(timer, in: context)) }
        #expect(app.go(to: 8, recipe, session, in: context))
        timers = try context.fetch(FetchDescriptor<KitchenTimer>())
        #expect(timers.contains { $0.name == "Bake" })
    }

    @Test func whatIsDoneEarlyLetsTheNextStepStartItsTimer() throws {
        let app = AppModel.test()
        let context = try app.context()
        let recipe = try #require(RecipeBook.recipe("rajma-chili"))
        #expect(app.startCooking(recipe, in: context))
        let session = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        #expect(app.go(to: 5, recipe, session, in: context))
        let onions = try context.fetch(FetchDescriptor<KitchenTimer>())
        #expect(onions.map(\.name) == ["Onions"])
        #expect(app.go(to: 6, recipe, session, in: context))
        #expect(CookingPlace(recipe, session).current == 5)
        #expect(app.stop(onions[0], in: context))
        #expect(app.go(to: 7, recipe, session, in: context))
        #expect(try context.fetch(FetchDescriptor<KitchenTimer>()).contains { $0.name == "Chili" })
    }

    @Test func aCanceledTimerStartsAgainOnceWithItsReminder() throws {
        let app = AppModel.test()
        let (recipe, session) = try start(app)
        let context = try app.context()
        let bake = recipe.steps.count - 1
        session.swipes = String(repeating: "d", count: bake)
        #expect(app.go(to: bake + 1, recipe, session, in: context))
        let timer = try #require(context.fetch(FetchDescriptor<KitchenTimer>()).first { !$0.isReminder })
        #expect(app.stop(timer, in: context))
        session.usedAt = .distantPast
        for _ in 0 ..< 2 { #expect(app.startAgain(bake, recipe, in: context)) }
        #expect(session.usedAt == app.world.now().addingTimeInterval(1200))
        let names = try context.fetch(FetchDescriptor<KitchenTimer>(sortBy: [SortDescriptor(\.end)])).map(\.name)
        #expect(names == ["Check on the bake", "Bake"])
    }

    @Test func whatNobodyFinishedStartsFromTheTopAfterADay() throws {
        let app = AppModel.test()
        let (recipe, session) = try start(app)
        let context = try app.context()
        #expect(app.go(to: 2, recipe, session, in: context))
        let now = app.world.now()
        #expect(!session.isOld(now: now.addingTimeInterval(20 * 3600)))
        #expect(session.isOld(now: now.addingTimeInterval(25 * 3600)))
        // From a build that didn't save when it was last used.
        session.startedAt = now.addingTimeInterval(-25 * 3600)
        session.usedAt = .distantPast
        #expect(app.startCooking(recipe, in: context))
        #expect(try context.fetch(FetchDescriptor<CookingSession>()).map(\.swipes) == [""])
    }

    @Test func startingAgainGoesOnWhereTheyWere() throws {
        let app = AppModel.test()
        let (recipe, session) = try start(app)
        let context = try app.context()
        #expect(app.go(to: 1, recipe, session, in: context))
        #expect(app.startCooking(recipe, in: context))
        #expect(try context.fetch(FetchDescriptor<CookingSession>()).map(\.swipes) == ["d"])
        // An update gave the recipe other steps.
        session.stepCount += 1
        #expect(CookingPlace(recipe, session).current == 0)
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

struct ReopeningTests {
    private let app = AppModel.test()

    @Test func onlyStepsThatWereOpenComeBack() throws {
        let context = try app.context()
        let recipe = try #require(RecipeBook.recipe("rajma-chili"))
        #expect(app.startCooking(recipe, in: context))
        let session = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        #expect(app.recipeToReopen([session]) == nil)
        #expect(app.setOpen(true, session, in: context))
        #expect(app.recipeToReopen([session])?.id == recipe.id)
        // Closed by hand.
        #expect(app.setOpen(false, session, in: context))
        #expect(app.recipeToReopen([session]) == nil)
    }

    @Test func aLongTimerKeepsTheStepsOpen() throws {
        let context = try app.context()
        let recipe = try #require(RecipeBook.recipes.first { $0.steps.contains { $0.timer?.minutes == 360 } })
        let step = try #require(recipe.steps.firstIndex { $0.timer?.minutes == 360 })
        #expect(app.startCooking(recipe, in: context))
        let session = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        #expect(app.setOpen(true, session, in: context))
        #expect(app.go(to: step + 1, recipe, session, in: context))
        #expect(session.openUntil == app.world.now().addingTimeInterval(10 * 3600))
    }

    @Test func yesterdaysDinnerAndAFinishedDishStayClosed() throws {
        let recipe = try #require(RecipeBook.recipe("rajma-chili"))
        let session = CookingSession(recipeID: recipe.id, stepCount: recipe.steps.count, startedAt: .distantPast)
        session.openUntil = app.world.now().addingTimeInterval(-60)
        #expect(app.recipeToReopen([session]) == nil)
        session.openUntil = app.world.now().addingTimeInterval(60)
        #expect(app.recipeToReopen([session])?.id == recipe.id)
        session.swipes = String(repeating: "d", count: recipe.steps.count)
        #expect(app.recipeToReopen([session]) == nil)
    }
}
