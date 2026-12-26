import Foundation
import Testing
@testable import MasalaMesa

/// Every recipe in the app, so that whoever adds one hears what's wrong with it. See docs/recipes.md.
struct RecipeBookTests {
    @Test func everyFileCanBeRead() {
        #expect(RecipeBook.shared.problems.isEmpty, "\(RecipeBook.shared.problems)")
        #expect(!RecipeBook.recipes.isEmpty)
        #expect(Set(RecipeBook.recipes.map(\.id)).count == RecipeBook.recipes.count)
    }

    @Test(arguments: RecipeBook.recipes) func everyRecipeIsWhole(_ recipe: Recipe) {
        let file = Bundle(for: AppModel.self).url(forResource: recipe.id, withExtension: "json")
        #expect(file != nil, "The id isn't the file's name")
        #expect(!recipe.title.trimmed.isEmpty && !recipe.summary.trimmed.isEmpty)
        #expect(recipe.serves > 0 && recipe.minutes > 0)
        #expect(!recipe.ingredients.isEmpty && !recipe.cook.isEmpty)
        #expect(recipe.ingredients.allSatisfy { !$0.name.trimmed.isEmpty })
        #expect(recipe.steps.allSatisfy { !$0.text.trimmed.isEmpty })
        for timer in recipe.steps.compactMap(\.timer) {
            #expect(!timer.name.trimmed.isEmpty && (1 ... 1440).contains(timer.minutes))
        }
    }

    /// A card said "Grate the cheddar" without saying how much.
    @Test(arguments: RecipeBook.recipes) func everyStepCanSayHowMuch(_ recipe: Recipe) {
        let names = recipe.ingredients.map(\.name)
        #expect(Set(names).count == names.count, "Two ingredients have the same name")
        #expect(recipe.ingredients.allSatisfy { !$0.amount.trimmed.isEmpty })
        for step in recipe.steps {
            #expect(recipe.ingredients(for: step).map(\.name) == step.uses, "Not an ingredient: \(step.text)")
            #expect(Set(step.uses).count == step.uses.count, "Named twice: \(step.text)")
        }
        let unused = Set(names).subtracting(recipe.steps.flatMap(\.uses))
        #expect(unused.isEmpty, "No step uses \(unused)")
    }

    /// The steps don't say the temperature, so the question has to be there. Cooked or tinned meat is fine without.
    @Test(arguments: RecipeBook.recipes) func rawMeatHasItsTemperature(_ recipe: Recipe) {
        let safe = ["stock", "broth", "cooked", "canned", "smoked", "lard", "gelatin", "sauce"]
        let raw = recipe.ingredients.filter { ingredient in
            !Set(ingredient.contains).isDisjoint(with: [.beef, .pork, .meat, .fish])
                && !safe.contains { ingredient.name.lowercased().contains($0) }
        }
        #expect(raw.isEmpty || recipe.cook.contains { $0.ready != nil }, "No step has `ready` for \(raw.map(\.name))")
    }

    /// As on the FDA's page. See docs/recipes.md.
    @Test func theTemperaturesAreTheFDAs() {
        #expect(Recipe.Ready.allCases.map(\.fahrenheit) == [165, 160, 145, 145])
    }

    @Test func aStepHasToSayWhatItUses() {
        let text = Data(#"{"text": "Grate the cheddar."}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(Recipe.Step.self, from: text) }
    }

    /// Catches a forgotten `contains` for the plainest words. It can't know everything: read the packet.
    @Test(arguments: RecipeBook.recipes) func plainWordsHaveTheirAllergen(_ recipe: Recipe) {
        let words: [Contained: String] = [
            .milk: "paneer yogurt cheese cheddar jack butter ghee cream crema queso cotija milk",
            .eggs: "egg mayonnaise", .fish: "salmon tilapia anchov", .shellfish: "shrimp crab lobster",
            .treeNuts: "almond cashew pistachio pecan walnut", .peanuts: "peanut", .soybeans: "soy tofu edamame",
            .wheat: "macaroni bread bun naan roti semolina seitan", .sesame: "sesame tahini",
            .beef: "beef", .pork: "pork bacon lard", .meat: "chicken lamb goat turkey", .animal: "honey gelatin",
        ]
        for ingredient in recipe.ingredients {
            let name = ingredient.name.lowercased()
            for (contained, list) in words {
                // Made from plants, whatever it's called.
                if contained == .milk, name.contains("coconut milk") || name.contains("peanut butter") { continue }
                for word in list.split(separator: " ") where name.contains(word) {
                    #expect(ingredient.contains.contains(contained), "\(ingredient.name) should say \(contained)")
                }
            }
        }
    }

    @Test func anIngredientHasToSayWhatItContains() {
        let text = Data(#"{"amount": "1", "name": "mystery"}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(Recipe.Ingredient.self, from: text) }
        let typo = Data(#"{"amount": "1", "name": "milk", "contains": ["mlik"]}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(Recipe.Ingredient.self, from: typo) }
    }
}

struct LabelsTests {
    private func labels(_ contents: [Contained]...) -> Labels {
        Labels(contents.enumerated().map { index, contains in
            Recipe.Ingredient(amount: "1", name: "food \(index)", contains: contains)
        })
    }

    @Test func theDietComesFromTheIngredients() {
        #expect(labels([]).diet == .vegan)
        #expect(labels([.wheat], [.peanuts]).diet == .vegan)
        #expect(labels([.milk]).diet == .vegetarian)
        #expect(labels([.animal]).diet == .vegetarian)
        #expect(labels([.milk], [.eggs]).diet == .vegetarianWithEggs)
        for meat in [Contained.beef, .pork, .meat, .fish, .shellfish] {
            #expect(labels([.milk], [meat]).diet == nil)
        }
    }

    @Test func wheatIsGluten() {
        #expect(labels([.wheat]).hasGluten)
        #expect(labels([.gluten]).hasGluten)
        #expect(!labels([.milk]).hasGluten)
    }

    @Test func eachAllergenSaysWhereItIs() {
        let found = labels([.sesame, .milk], [.milk], [.beef]).allergens
        #expect(found == [
            Labels.Allergen(content: .milk, sources: ["food 0", "food 1"]),
            Labels.Allergen(content: .sesame, sources: ["food 0"]),
        ])
        #expect(Contained.allergens.count == 9)
    }
}
