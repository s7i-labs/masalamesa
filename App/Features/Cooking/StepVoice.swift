import Foundation
import SwiftData

/// For messy hands: what Siri says to "next step" and "read the step". It goes by the same rules as the Next button.
extension AppModel {
    func nextStepByVoice(in context: ModelContext, _ keeper: AlarmKeeper) async -> String {
        guard let (recipe, session) = cookingNow(in: context) else { return String(localized: .Cooking.voiceNothing) }
        let place = CookingPlace(recipe, session)
        if keeper.readsAhead == recipe.id, place.current < place.total {
            // What's on the screen isn't cooked yet, so there's nothing to go on from. Back to where they are.
            keeper.readsAhead = nil
            keeper.voiceMoves += 1
            let back = String(localized: .Cooking.voiceAhead(number: place.current + 1))
            return "\(back) \(words(recipe, session, in: context))"
        }
        guard place.current < place.total else { return words(recipe, session, in: context) }
        let now = world.now()
        if let timer = waits(for: place, recipe, now, in: context) {
            return String(localized: .Cooking.voiceWait(name: timer.name, time: left(timer)))
        }
        let isNew = place.current == place.doneCount
        guard go(to: place.current + 1, recipe, session, in: context) else {
            return String(localized: .Cooking.voiceFailed)
        }
        keeper.voiceMoves += 1
        var said: [String] = []
        if isNew, let timer = recipe.steps[place.current].timer {
            // The app may be in the background, where nothing else tells iOS about the timer, and where nobody would
            // see the question about alarms.
            await keeper.match(self, asks: false)
            said = [String(localized: .Cooking.voiceStarted(name: timer.name))]
            if !keeper.canRing { said.append(String(localized: .Cooking.voiceQuiet)) }
        }
        return (said + [words(recipe, session, in: context)]).joined(separator: " ")
    }

    func stepByVoice(in context: ModelContext) -> String {
        guard let (recipe, session) = cookingNow(in: context) else { return String(localized: .Cooking.voiceNothing) }
        return words(recipe, session, in: context)
    }

    /// The dish whose steps they looked at last.
    private func cookingNow(in context: ModelContext) -> (Recipe, CookingSession)? {
        do {
            let sessions = try context.fetch(FetchDescriptor<CookingSession>()).filter { !$0.isOld(now: world.now()) }
            let dishes = sessions.sorted { ($0.openedAt, $0.startedAt) > ($1.openedAt, $1.startedAt) }
                .compactMap { session in RecipeBook.recipe(session.recipeID).map { ($0, session) } }
            // The chili goes on when the rice is done.
            return dishes.first { CookingPlace($0, $1).current < $0.steps.count } ?? dishes.first
        } catch {
            world.record(.failed(.readRecipes, error))
            return nil
        }
    }

    /// The timer that keeps them from going on, if there is one: the last to end.
    private func waits(
        for place: CookingPlace, _ recipe: Recipe, _ now: Date, in context: ModelContext
    ) -> KitchenTimer? {
        do {
            let timers = try context.fetch(FetchDescriptor<KitchenTimer>())
            let running = Set(recipe.ends(timers, after: now).keys)
            let next = place.current + 1
            guard next > max(place.doneCount, recipe.furthest(from: place.doneCount, running: running)) else {
                return nil
            }
            let needed = Set(recipe.needs(at: place.current).map { KitchenTimer.source(recipe.id, step: $0) })
            return timers.filter { needed.contains($0.source) && $0.end > now }.max { $0.end < $1.end }
        } catch {
            world.record(.failed(.save, error))
            return nil
        }
    }

    private func words(_ recipe: Recipe, _ session: CookingSession, in context: ModelContext) -> String {
        let place = CookingPlace(recipe, session)
        guard place.current < place.total else { return ending(recipe, in: context) }
        let step = recipe.steps[place.current].shown(in: units)
        let id = recipe.id
        var batch = Batch.whole
        do {
            let saved = FetchDescriptor<Gathering>(predicate: #Predicate { $0.recipeID == id })
            batch = try recipe.batch(context.fetch(saved).first)
        } catch {
            world.record(.failed(.readRecipes, error))
        }
        let amounts = recipe.ingredients(for: step).map { $0.scaled(batch, units) }.map { "\($0.amount) \($0.name)" }
        let needs = amounts.isEmpty ? nil : amounts.formatted() + "."
        let parts = [step.text, needs, step.reminder].compactMap(\.self)
        return Units.spoken(parts.joined(separator: " "))
    }

    /// Nobody comes to the table while it's still in the oven.
    private func ending(_ recipe: Recipe, in context: ModelContext) -> String {
        do {
            if let last = try recipe.lastTimer(context.fetch(FetchDescriptor<KitchenTimer>()), after: world.now()) {
                return String(localized: .Cooking.voiceLast(name: last.name, time: left(last)))
            }
        } catch {
            world.record(.failed(.save, error))
        }
        return String(localized: .Cooking.voiceDone)
    }

    private func left(_ timer: KitchenTimer) -> String {
        let minutes = (timer.end.timeIntervalSince(world.now()) / 60).rounded(.up)
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}
