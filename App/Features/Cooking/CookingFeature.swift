import SwiftData
import SwiftUI

/// Swiping through a recipe, card by card. A step's timer starts when its card is swiped away as done.
struct CookingFeature: FeatureParts {
    nonisolated var saved: [SavedKind] {
        [SavedKind(CookingSession.self, title: .Cooking.title, sort: [SortDescriptor(\.startedAt)]) { session in
            let title = RecipeBook.recipe(session.recipeID)?.title ?? session.recipeID
            return "\(title): \(session.swipes.count(where: { $0 == Swipe.done.rawValue }))/\(session.stepCount)"
        }]
    }
}

extension CookingDeck {
    init(_ recipe: Recipe, _ session: CookingSession) {
        let isSame = session.stepCount == recipe.steps.count
        self.init(prep: recipe.prep.count, cook: recipe.cook.count, saved: isSame ? session.swipes : "")
    }
}

extension AppModel {
    /// Goes on where they were, if they had started. False if it couldn't be saved.
    func startCooking(_ recipe: Recipe, in context: ModelContext) -> Bool {
        let id = recipe.id
        do {
            let found = FetchDescriptor<CookingSession>(predicate: #Predicate { $0.recipeID == id })
            if try context.fetchCount(found) > 0 { return true }
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        context.insert(CookingSession(recipeID: id, stepCount: recipe.steps.count, startedAt: world.now()))
        return save(context)
    }

    /// The card and its timer are saved together, so there's never one without the other.
    func swipe(_ swipe: Swipe, _ recipe: Recipe, _ session: CookingSession, in context: ModelContext) -> Bool {
        var deck = CookingDeck(recipe, session)
        let timer = swipe == .done ? deck.current.flatMap { recipe.steps[$0].timer } : nil
        deck.swipe(swipe)
        keep(deck, in: session)
        if let timer {
            let end = world.now().addingTimeInterval(Double(timer.minutes) * 60)
            context.insert(KitchenTimer(name: timer.name, end: end, source: Self.source(recipe, deck)))
        }
        guard save(context) else { return false }
        if let timer { world.record(.timerStarted(minutes: timer.minutes)) }
        return true
    }

    /// Also stops the timer that the swipe started.
    func undoSwipe(_ recipe: Recipe, _ session: CookingSession, in context: ModelContext) -> Bool {
        var deck = CookingDeck(recipe, session)
        let source = Self.source(recipe, deck)
        deck.undo()
        do {
            try context.fetch(FetchDescriptor<KitchenTimer>(predicate: #Predicate { $0.source == source }))
                .forEach(context.delete)
        } catch {
            world.record(.failed(.save, error))
            return false
        }
        keep(deck, in: session)
        return save(context)
    }

    private func keep(_ deck: CookingDeck, in session: CookingSession) {
        session.swipes = deck.saved
        session.stepCount = deck.total
    }

    private static func source(_ recipe: Recipe, _ deck: CookingDeck) -> String {
        "\(recipe.id)#\(deck.swipes.count)"
    }
}
