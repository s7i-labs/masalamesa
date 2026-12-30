import Testing
@testable import MasalaMesa

struct RecipeTextTests {
    @Test func aSharedRecipeHasAllThatSomeoneWithoutTheAppNeeds() throws {
        let recipe = try #require(RecipeBook.recipe("chicken-tikka-quesadillas"))
        let words = recipe.words(.whole, .asWritten)
        #expect(words.hasPrefix(recipe.title))
        for step in recipe.steps { #expect(words.contains(step.text)) }
        for ingredient in recipe.ingredients { #expect(words.contains("\(ingredient.amount) \(ingredient.name)")) }
        for allergen in recipe.labels.allergens { #expect(words.contains(String(localized: allergen.line))) }
        #expect(words.contains("Is the meat ready? 165°F"))
        for check in recipe.steps.compactMap(\.timer?.checks).joined() { #expect(words.contains(check.name)) }
        #expect(words.contains(String(localized: .Recipes.sampleNote)) == recipe.sample)
    }

    @Test func aSharedDoubleHasTheDoubleAmounts() throws {
        let recipe = try #require(RecipeBook.recipe("masala-mac-and-cheese"))
        #expect(recipe.words(.double, .asWritten).contains("2 lb elbow macaroni"))
        #expect(recipe.words(.double, .asWritten).contains(String(localized: .Recipes.batchNote)))
    }

    @Test func aPrintedPageHasTheSameWordsAndNoCode() throws {
        let recipe = try #require(RecipeBook.recipe("chicken-tikka-quesadillas"))
        let page = recipe.page(.whole, .asWritten)
        #expect(page.contains("<h1>\(recipe.title)</h1>"))
        for step in recipe.steps { #expect(page.contains(Units.fractions(step.text))) }
        #expect(page.contains(String(localized: .Recipes.allergenNote)))
        #expect(!page.contains("\n"))
        #expect(Recipe.block("p", "<b>1/2 cup</b> salt & oil") == "<p>&lt;b&gt;½ cup&lt;/b&gt; salt &amp; oil</p>")
    }
}
