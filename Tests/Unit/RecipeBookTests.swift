import Foundation
import Testing
@testable import MasalaMesa

/// Every recipe in the app, so that whoever adds one hears what's wrong with it. See docs/recipes.md.
struct RecipeBookTests {
    @Test func everyFileCanBeRead() {
        #expect(RecipeBook.bundled.problems.isEmpty, "\(RecipeBook.bundled.problems)")
        #expect(!RecipeBook.bundled.recipes.isEmpty)
        #expect(Set(RecipeBook.bundled.recipes.map(\.id)).count == RecipeBook.bundled.recipes.count)
    }

    @Test(arguments: RecipeBook.bundled.recipes) func everyRecipeIsRight(_ recipe: Recipe) {
        #expect(recipe.problems == [])
        let file = Bundle(for: AppModel.self).url(forResource: recipe.id, withExtension: "json")
        #expect(file != nil, "The id isn't the file's name")
    }

    /// As on the FDA's page. See docs/recipes.md.
    @Test func theTemperaturesAreTheFDAs() {
        #expect(Recipe.Ready.allCases.map(\.fahrenheit) == [165, 160, 145, 145])
    }

    @Test func aStepHasToSayWhatItUses() {
        let text = Data(#"{"text": "Grate the cheddar."}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(Recipe.Step.self, from: text) }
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
