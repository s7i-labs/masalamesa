import Foundation

/// A recipe's labels in words, for the cards and the recipe itself.
extension Labels {
    /// What it is and what some people don't eat, such as Vegetarian, No gluten ingredients.
    var facts: [LocalizedStringResource] {
        var facts: [LocalizedStringResource] = []
        switch diet {
        case .vegan: facts.append(.Recipes.vegan)
        case .vegetarian: facts.append(.Recipes.vegetarian)
        case .vegetarianWithEggs: facts.append(.Recipes.vegetarianWithEggs)
        case nil: break
        }
        if hasBeef { facts.append(.Recipes.hasBeef) }
        if hasPork { facts.append(.Recipes.hasPork) }
        facts.append(hasGluten ? .Recipes.hasGluten : .Recipes.noGluten)
        return facts
    }

    /// Such as "Contains milk and wheat".
    var allergenLine: LocalizedStringResource {
        if allergens.isEmpty { return .Recipes.noAllergens }
        let names = allergens.map { String(localized: $0.content.name) }
        return .Recipes.contains(list: names.formatted(.list(type: .and)))
    }
}

extension Labels.Allergen {
    /// With the ingredients it's in, such as "Tree nuts: pistachios". The kind of nut or fish matters to people.
    var line: LocalizedStringResource {
        .Recipes.allergenFrom(
            allergen: String(localized: content.name).localizedCapitalized,
            ingredients: sources.formatted(.list(type: .and))
        )
    }
}

extension Contained {
    /// The FDA's words for the nine allergens. The rest are only shown as facts.
    var name: LocalizedStringResource {
        switch self {
        case .milk: .Recipes.foodMilk
        case .eggs: .Recipes.foodEggs
        case .fish: .Recipes.foodFish
        case .shellfish: .Recipes.foodShellfish
        case .treeNuts: .Recipes.foodTreeNuts
        case .peanuts: .Recipes.foodPeanuts
        case .wheat: .Recipes.foodWheat
        case .soybeans: .Recipes.foodSoybeans
        case .sesame: .Recipes.foodSesame
        case .gluten: .Recipes.foodGluten
        case .beef: .Recipes.foodBeef
        case .pork: .Recipes.foodPork
        case .meat: .Recipes.foodMeat
        case .animal: .Recipes.foodAnimal
        }
    }
}
