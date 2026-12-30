import Foundation

/// One recipe, as it's written in App/Features/Recipes/Book. docs/recipes.md explains the format.
nonisolated struct Recipe: Decodable, Identifiable, Equatable {
    /// The file's name. Favorites are saved by it, so never change one after a release.
    let id: String
    let title: String
    let summary: String
    /// Made up to try the app with, and not cooked by anyone. The app says so.
    let sample: Bool
    let look: Look
    let serves: Int
    /// From start to finish, waiting included.
    let minutes: Int
    let ingredients: [Ingredient]
    let prep: [Step]
    let cook: [Step]

    enum Look: String, Decodable, CaseIterable {
        case marigold, chile, taco, samosa, coriander, molcajete
    }

    struct Ingredient: Decodable, Equatable {
        let amount: String
        let name: String
        /// Needed for each one, even if it's empty. So a forgotten allergen can't look like there is none.
        let contains: [Contained]
    }

    struct Step: Decodable, Equatable {
        let text: String
        /// The names of the ingredients it handles, so that the step can say how much of each.
        /// Needed for each step, even if it's empty. So a forgotten amount can't go unnoticed.
        let uses: [String]
        /// Starts by itself when they go on from this step.
        let timer: StepTimer?
        /// Offers "Is the meat ready?". On the step after the cooking, as that's the one in front when someone wonders.
        let ready: Ready?
        /// The names of earlier timers that have to be done first. Any other can run on meanwhile.
        let after: [String]?
        /// One line at the moment it matters, such as "Is the oven heating up?".
        let reminder: String?
    }

    /// When meat or fish is ready. The FDA's temperatures, read on 26 December 2026:
    /// https://www.fda.gov/food/buy-store-serve-safe-food/safe-food-handling
    enum Ready: String, Decodable, CaseIterable {
        case poultry, groundMeat
        /// Of beef, pork, veal or lamb. It also rests for 3 minutes.
        case wholeCut
        case fish

        var fahrenheit: Int {
            switch self {
            case .poultry: 165
            case .groundMeat: 160
            case .wholeCut, .fish: 145
            }
        }
    }

    struct StepTimer: Decodable, Equatable {
        let name: String
        let minutes: Int
        /// What to do partway, such as "Flip the quesadillas" after 3 minutes.
        let checks: [Check]?
    }

    struct Check: Decodable, Equatable {
        let name: String
        let minutes: Int
    }

    /// What a step has to do with the timers that run.
    enum Waiting: Equatable {
        /// Not before these are done.
        case until([String])
        /// They run by themselves meanwhile.
        case meanwhile([String])
    }

    /// - Parameter running: the places of the steps whose timers still run.
    func waiting(at index: Int, running: Set<Int>) -> Waiting? {
        let names = steps.indices.filter { $0 < index && running.contains($0) }.compactMap { steps[$0].timer?.name }
        let needed = names.filter { steps[index].after?.contains($0) == true }
        if !needed.isEmpty { return .until(needed) }
        return names.isEmpty ? nil : .meanwhile(names)
    }

    /// The timers a step can't do without, as the places of the steps that start them.
    func needs(at index: Int) -> [Int] {
        guard steps.indices.contains(index), let after = steps[index].after else { return [] }
        return (0 ..< index).filter { step in steps[step].timer.map { after.contains($0.name) } ?? false }
    }

    /// How far the cooking can be: up to the first step that needs a timer that still runs, or the end. The cheese
    /// can't go in before the macaroni is done, so the bake can't start. People can still read on: `CookingPlace.look`.
    /// - Parameter running: the places of the steps whose timers still run.
    func furthest(from done: Int, running: Set<Int>) -> Int {
        // Going past a step starts its timer, so that one runs too.
        (done ..< max(done, steps.count)).first { index in
            needs(at: index).contains { running.contains($0) || $0 >= done }
        } ?? steps.count
    }

    var steps: [Step] {
        prep + cook
    }

    /// What a step needs, in the order the step names it.
    func ingredients(for step: Step) -> [Ingredient] {
        step.uses.compactMap { name in ingredients.first { $0.name == name } }
    }

    var labels: Labels {
        Labels(ingredients)
    }
}

/// What can be in an ingredient that someone may need to know about.
nonisolated enum Contained: String, Decodable, CaseIterable {
    /// The nine major food allergens, in the FDA's order. Read on 25 December 2026:
    /// https://www.fda.gov/food/nutrition-food-labeling-and-critical-foods/food-allergies
    case milk, eggs, fish, shellfish, treeNuts, peanuts, wheat, soybeans, sesame
    /// From wheat, rye, barley or their crossbreeds. Wheat counts without saying so. The FDA's meaning:
    /// https://www.fda.gov/consumers/consumer-updates/gluten-free-means-what-it-says
    case gluten
    case beef, pork
    /// Any other, such as chicken or lamb, and stock made from it.
    case meat
    /// From an animal but not its meat, such as honey. Gelatin is made from meat, fish or skin: say which.
    case animal

    static let allergens: [Contained] = [
        .milk, .eggs, .fish, .shellfish, .treeNuts, .peanuts, .wheat, .soybeans, .sesame,
    ]
}

/// What a recipe's labels say. Always worked out from its ingredients, never written by hand.
nonisolated struct Labels: Equatable {
    enum Diet {
        case vegan, vegetarian
        /// Said apart, because many vegetarians don't eat eggs.
        case vegetarianWithEggs
    }

    struct Allergen: Equatable {
        let content: Contained
        /// The ingredients it's in.
        let sources: [String]
    }

    let allergens: [Allergen]
    let diet: Diet?
    let hasGluten: Bool
    let hasBeef: Bool
    let hasPork: Bool

    init(_ ingredients: [Recipe.Ingredient]) {
        let all = Set(ingredients.flatMap(\.contains))
        allergens = Contained.allergens.filter(all.contains).map { content in
            Allergen(content: content, sources: ingredients.filter { $0.contains.contains(content) }.map(\.name))
        }
        if !all.isDisjoint(with: [.beef, .pork, .meat, .fish, .shellfish]) {
            diet = nil
        } else if all.contains(.eggs) {
            diet = .vegetarianWithEggs
        } else {
            diet = all.isDisjoint(with: [.milk, .animal]) ? .vegan : .vegetarian
        }
        hasGluten = !all.isDisjoint(with: [.gluten, .wheat])
        hasBeef = all.contains(.beef)
        hasPork = all.contains(.pork)
    }
}
