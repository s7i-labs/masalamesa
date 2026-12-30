import Foundation

// swiftlint:disable english_phrase - for whoever writes a recipe, in the tests. The app shows none of it.

/// What's wrong with a recipe, for whoever adds one. The app checks each one it downloads too, and leaves out any with
/// a problem, so nothing here may trust the numbers in the file.
nonisolated extension Recipe {
    var problems: [String] {
        wholeness + waits + amounts + ingredients.flatMap(Self.missingAllergens)
    }

    private var wholeness: [String] {
        var found: [String] = []
        func need(_ isFine: Bool, _ problem: String) {
            if !isFine { found.append(problem) }
        }
        need(id.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil, "the id has more than letters, digits and dashes")
        need((1 ... 100).contains(serves), "`serves` isn't from 1 to 100")
        need((1 ... 10080).contains(minutes), "`minutes` isn't from 1 to 10080, which is a week")
        need(!ingredients.isEmpty && !cook.isEmpty, "there are no ingredients or no `cook` steps")
        need(ingredients.count <= 100 && steps.count <= 100, "there are more than 100 ingredients or steps")
        let names = steps.compactMap(\.timer).flatMap { [$0.name] + ($0.checks ?? []).map(\.name) }
        let texts = [title, summary] + ingredients.flatMap { [$0.name, $0.amount] } + steps.map(\.text)
            + steps.compactMap(\.reminder) + names
        need(texts.allSatisfy { !$0.trimmed.isEmpty }, "a text is empty")
        need(texts.allSatisfy { $0.count <= 500 }, "a text is longer than 500 characters")
        return found
    }

    /// Or a step would wait for nothing, or say to go on with what isn't ready.
    private var waits: [String] {
        var found: [String] = []
        for (index, step) in steps.enumerated() {
            let earlier = steps[..<index].compactMap(\.timer?.name)
            if !Set(step.after ?? []).isSubset(of: earlier) {
                found.append("`after` isn't an earlier timer: \(step.text)")
            }
            guard let timer = step.timer else { continue }
            if !(1 ... 1440).contains(timer.minutes) { found.append("\(timer.name) isn't from 1 to 1440 minutes") }
            if (timer.checks ?? []).contains(where: { $0.minutes < 1 || $0.minutes >= timer.minutes }) {
                found.append("a check isn't during its timer: \(timer.name)")
            }
            let later = steps[(index + 1)...]
            if !later.isEmpty, !later.contains(where: { $0.after?.contains(timer.name) == true }) {
                found.append("no step has `after` for \(timer.name)")
            }
        }
        return found
    }

    /// A step once said "Grate the cheddar" without saying how much.
    private var amounts: [String] {
        var found: [String] = []
        let names = ingredients.map(\.name)
        if Set(names).count != names.count { found.append("two ingredients have the same name") }
        for ingredient in ingredients where !Measure.canScale(ingredient.amount) {
            found.append("the app can't halve the amount of \(ingredient.name). Write it such as 1 1/2 cups, "
                + "and put the size of each piece in the name")
        }
        for step in steps {
            if !Set(step.uses).isSubset(of: names) { found.append("`uses` has no such ingredient: \(step.text)") }
            if Set(step.uses).count != step.uses.count { found.append("`uses` names one twice: \(step.text)") }
        }
        let unused = Set(names).subtracting(steps.flatMap(\.uses)).sorted()
        if !unused.isEmpty { found.append("no step uses \(unused.formatted())") }
        // The steps don't say the temperature, so the question has to be there. Cooked or tinned meat is fine without.
        let safe = ["stock", "broth", "cooked", "canned", "smoked", "lard", "gelatin", "sauce"]
        let raw = ingredients.filter { ingredient in
            !Set(ingredient.contains).isDisjoint(with: [.beef, .pork, .meat, .fish])
                && !safe.contains { ingredient.name.lowercased().contains($0) }
        }
        if !raw.isEmpty, !cook.contains(where: { $0.ready != nil }) {
            found.append("no `cook` step has `ready` for \(raw.map(\.name).formatted())")
        }
        return found
    }

    private static let words: [Contained: [String]] = [
        .milk: ["paneer", "yogurt", "cheese", "cheddar", "jack", "butter", "ghee", "cream", "crema", "queso", "cotija",
                "milk"],
        .eggs: ["egg", "mayonnaise"], .fish: ["salmon", "tilapia", "anchov"], .shellfish: ["shrimp", "crab", "lobster"],
        .treeNuts: ["almond", "cashew", "pistachio", "pecan", "walnut"], .peanuts: ["peanut"],
        .soybeans: ["soy", "tofu", "edamame"],
        .wheat: ["macaroni", "bread", "bun", "naan", "roti", "semolina", "seitan"], .sesame: ["sesame", "tahini"],
        .beef: ["beef"], .pork: ["pork", "bacon", "lard"], .meat: ["chicken", "lamb", "goat", "turkey"],
        .animal: ["honey"],
    ]

    /// A forgotten `contains`, for the plainest words. It can't know everything: read the packet.
    private static func missingAllergens(_ ingredient: Ingredient) -> [String] {
        let name = ingredient.name.lowercased()
        // Or it would count as vegetarian.
        if name.contains("gelatin"), Set(ingredient.contains).isDisjoint(with: [.beef, .pork, .meat, .fish]) {
            return ["\(ingredient.name) needs the animal it's from in `contains`: beef, pork, meat or fish"]
        }
        return Contained.allCases.filter { contained in
            // Made from plants, whatever it's called.
            if contained == .milk, name.contains("coconut milk") || name.contains("peanut butter") { return false }
            return !ingredient.contains.contains(contained) && (words[contained] ?? []).contains(where: name.contains)
        }.map { "\(ingredient.name) should have `\($0.rawValue)` in `contains`" }
    }
}

// swiftlint:enable english_phrase
