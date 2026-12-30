import SwiftData
import SwiftUI

/// Going through a recipe step by step. Going past a step starts its timer.
struct CookingFeature: FeatureParts {
    nonisolated var saved: [SavedKind] {
        [SavedKind(CookingSession.self, title: .Cooking.title, sort: [SortDescriptor(\.startedAt)]) { session in
            let title = RecipeBook.recipe(session.recipeID)?.title ?? session.recipeID
            let place = CookingPlace(total: session.stepCount, saved: session.swipes)
            return "\(title): \(place.doneCount)/\(place.total)"
        }]
    }

    func start(_ app: AppModel) {
        #if !targetEnvironment(macCatalyst)
            StepActions.next = {
                guard let context = app.store?.mainContext else { return String(localized: .Cooking.voiceLocked) }
                return await app.nextStepByVoice(in: context, .main)
            }
            StepActions.current = {
                app.store.map { app.stepByVoice(in: $0.mainContext) } ?? String(localized: .Cooking.voiceLocked)
            }
        #endif
    }
}

extension CookingPlace {
    init(_ recipe: Recipe, _ session: CookingSession) {
        let isSame = session.stepCount == recipe.steps.count
        self.init(total: recipe.steps.count, saved: isSame ? session.swipes : "")
    }
}

extension Recipe {
    /// When its running timers are done, by the place of the step that started them.
    func ends(_ timers: [KitchenTimer], after now: Date) -> [Int: Date] {
        let running = Dictionary(timers.filter { $0.end > now }.map { ($0.source, $0.end) }) { max($0, $1) }
        return Dictionary(uniqueKeysWithValues: steps.indices.compactMap { step in
            running[KitchenTimer.source(id, step: step)].map { (step, $0) }
        })
    }

    /// The last of its timers to be done, if any still runs.
    func lastTimer(_ timers: [KitchenTimer], after now: Date) -> KitchenTimer? {
        let mine = timers.filter { $0.source.hasPrefix(id + "#") && !$0.isReminder && $0.end > now }
        return mine.max { $0.end < $1.end }
    }
}

extension AppModel {
    /// Goes on where they were, if they had started and it's not a day ago. False if it couldn't be saved.
    func startCooking(_ recipe: Recipe, in context: ModelContext) -> Bool {
        let id = recipe.id
        do {
            let found = FetchDescriptor<CookingSession>(predicate: #Predicate { $0.recipeID == id })
            let sessions = try context.fetch(found)
            if sessions.contains(where: { !$0.isOld(now: world.now()) }) { return true }
            sessions.forEach(context.delete)
            try removeOldTicks(id, in: context)
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        context.insert(CookingSession(recipeID: id, stepCount: recipe.steps.count, startedAt: world.now()))
        return save(context)
    }

    /// A longer one is another day's cooking.
    private static let pause = 4.0 * 3600

    /// The steps are on the screen, or no longer.
    func setOpen(_ isOpen: Bool, _ session: CookingSession, in context: ModelContext) -> Bool {
        if isOpen {
            session.openedAt = world.now()
            keep(session, minutes: 0)
        } else {
            session.openUntil = .distantPast
        }
        return save(context)
    }

    /// It's in use for as long as its timers run.
    private func keep(_ session: CookingSession, minutes: Int) {
        let end = world.now().addingTimeInterval(Double(minutes) * 60)
        session.usedAt = max(session.usedAt, end)
        session.openUntil = max(session.openUntil, end.addingTimeInterval(Self.pause))
    }

    /// The recipe whose steps were on the screen when the app went away. Not the next day, and not once the dish is
    /// done: then the list is the better place to start.
    func recipeToReopen(_ sessions: [CookingSession]) -> Recipe? {
        let last = sessions.filter { $0.openUntil > world.now() }.max { $0.openUntil < $1.openUntil }
        guard let last, let recipe = RecipeBook.recipe(last.recipeID),
              CookingPlace(recipe, last).current < recipe.steps.count
        else { return nil }
        return recipe
    }

    /// Only as far as the timers allow. The step and the timers it starts are saved together, so there's never one
    /// without the other.
    func go(to next: Int, _ recipe: Recipe, _ session: CookingSession, in context: ModelContext) -> Bool {
        var place = CookingPlace(recipe, session)
        let finished: Range<Int>
        do {
            let running = try recipe.ends(context.fetch(FetchDescriptor<KitchenTimer>()), after: world.now())
            let last = recipe.furthest(from: place.doneCount, running: Set(running.keys))
            finished = place.go(to: min(next, last))
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        session.swipes = place.saved
        session.stepCount = place.total
        let started = finished.compactMap { step in recipe.steps[step].timer.map { (step, $0) } }
        // Something that freezes for 6 hours isn't forgotten after 4.
        keep(session, minutes: started.map(\.1.minutes).max() ?? 0)
        for (step, timer) in started { insert(timer, of: step, recipe, in: context) }
        guard save(context) else { return false }
        for (_, timer) in started { world.record(.timerStarted(minutes: timer.minutes)) }
        return true
    }

    /// Once more, after it was canceled or has ended. With its reminders. Nothing while it still runs.
    func startAgain(_ step: Int, _ recipe: Recipe, in context: ModelContext) -> Bool {
        guard let timer = recipe.steps[step].timer else { return true }
        let source = KitchenTimer.source(recipe.id, step: step)
        do {
            let saved = FetchDescriptor<KitchenTimer>(predicate: #Predicate { $0.source == source })
            if try context.fetchCount(saved) > 0 { return true }
            let id = recipe.id
            try context.fetch(FetchDescriptor<CookingSession>(predicate: #Predicate { $0.recipeID == id }))
                .forEach { keep($0, minutes: timer.minutes) }
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        insert(timer, of: step, recipe, in: context)
        guard save(context) else { return false }
        world.record(.timerStarted(minutes: timer.minutes))
        return true
    }

    private func insert(_ timer: Recipe.StepTimer, of step: Int, _ recipe: Recipe, in context: ModelContext) {
        let source = KitchenTimer.source(recipe.id, step: step)
        let end = world.now().addingTimeInterval(Double(timer.minutes) * 60)
        context.insert(KitchenTimer(name: timer.name, end: end, source: source))
        for check in timer.checks ?? [] {
            let end = world.now().addingTimeInterval(Double(check.minutes) * 60)
            context.insert(KitchenTimer(name: check.name, end: end, source: source + "!"))
        }
    }
}
