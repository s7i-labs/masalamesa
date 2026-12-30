import Foundation
import Testing
@testable import MasalaMesa

struct AmountTests {
    private func line(_ amount: String, _ name: String, _ batch: Batch) -> String {
        let new = Recipe.Ingredient(amount: amount, name: name, contains: []).scaled(batch, .asWritten)
        return "\(new.amount) \(new.name)"
    }

    @Test(arguments: [
        ("3 cups (12 oz)", "1 1/2 cups (6 oz)", "6 cups (24 oz)"),
        ("1 1/2 cups", "3/4 cup", "3 cups"),
        ("1/2 cup", "1/4 cup", "1 cup"),
        // There's no cup for half of a third, or for three eighths.
        ("1/3 cup", "2 tbsp + 2 tsp", "2/3 cup"),
        ("3/4 cup (6 oz)", "1/3 cup + 2 tsp (3 oz)", "1 1/2 cups (12 oz)"),
        ("1/4 cup", "2 tbsp", "1/2 cup"),
        ("3 tbsp", "1 tbsp + 1 1/2 tsp", "6 tbsp"),
        ("1 tbsp", "1 1/2 tsp", "2 tbsp"),
        ("1/2 tsp", "1/4 tsp", "1 tsp"),
        ("1/8 tsp", "a pinch", "1/4 tsp"),
        ("1 lb", "1/2 lb", "2 lb"),
        ("1.5 kg", "3/4 kg", "3 kg"),
        ("75 g", "38 g", "150 g"),
        ("4 cloves", "2 cloves", "8 cloves"),
        ("2-3 cloves", "1-1 1/2 cloves", "4-6 cloves"),
        // A can stays the size it is.
        ("2 cans (15 oz)", "1 can (15 oz)", "4 cans (15 oz)"),
        ("1 14-oz can", "1/2 14-oz can", "2 14-oz cans"),
    ]) func amountsAreHalvedAndDoubled(_ amount: String, _ half: String, _ double: String) {
        #expect(line(amount, "food", .half) == half + " food")
        #expect(line(amount, "food", .double) == double + " food")
        #expect(line(amount, "food", .whole) == amount + " food")
    }

    @Test(arguments: [
        ("3 cups (12 oz)", "4 1/2 cups (18 oz)", "9 cups (36 oz)"), ("1/2 tsp", "3/4 tsp", "1 1/2 tsp"),
        // There's no such spoon.
        ("1/4 tsp", "1/4 tsp + 1/8 tsp", "3/4 tsp"), ("3/4 tsp", "1 tsp + 1/8 tsp", "2 1/4 tsp"),
        ("1/4 cup", "1/3 cup + 2 tsp", "3/4 cup"), ("1/3 cup", "1/2 cup", "1 cup"),
        ("2 tsp", "1 tbsp", "2 tbsp"), ("3 tsp", "1 tbsp + 1 1/2 tsp", "3 tbsp"),
        ("1 tbsp", "1 tbsp + 1 1/2 tsp", "3 tbsp"), ("1 can (15 oz)", "1 1/2 cans (15 oz)", "3 cans (15 oz)"),
    ]) func amountsForAFewMore(_ amount: String, _ more: String, _ triple: String) {
        #expect(line(amount, "food", .more) == more + " food")
        #expect(line(amount, "food", .triple) == triple + " food")
    }

    @Test func whatIsCountedChangesItsName() {
        #expect(line("1", "large onion", .double) == "2 large onions")
        #expect(line("1", "large onion", .half) == "1/2 large onion")
        #expect(line("1/2", "red onion", .double) == "1 red onion")
        #expect(line("2", "limes", .half) == "1 lime")
        #expect(line("2", "green chiles", .half) == "1 green chile")
        #expect(line("1", "chipotle in adobo", .double) == "2 chipotles in adobo")
        #expect(line("2", "tomatoes, diced", .half) == "1 tomato, diced")
        #expect(line("1 large", "egg", .double) == "2 large eggs")
        #expect(line("12", "corn tortillas", .half) == "6 corn tortillas")
        // A cup of peas is still peas.
        #expect(line("1 cup", "peas", .half) == "1/2 cup peas")
    }

    @Test func whatHasNoNumberStays() {
        #expect(line("to taste", "salt", .double) == "to taste salt")
        #expect(Measure.canScale("to taste") && Measure.canScale("2 cans"))
        #expect(!Measure.canScale("½ cup") && !Measure.canScale("1½ cups") && !Measure.canScale("some"))
    }

    @Test func halfOfAnOddNumberOfPeopleIsNotOffered() {
        #expect(Batch.choices(serves: 5) == [.whole, .double, .triple])
        #expect(Batch.choices(serves: 6).map { $0.serves(6) } == [3, 6, 9, 12, 18])
    }

    /// To be read by whoever adds a recipe, and nothing in the app may go wrong with what a website sends.
    @Test func noAmountIsLost() {
        for recipe in RecipeBook.bundled.recipes {
            // A pinch stays a pinch.
            for ingredient in recipe.ingredients where !ingredient.amount.hasPrefix("a pinch") {
                #expect(ingredient.scaled(.half, .asWritten) != ingredient
                    && ingredient.scaled(.double, .asWritten) != ingredient)
            }
        }
        for amount in ["1/0 cup", "99999999999 cups", "", "/", "1/", "1.", "9999/9999", "1 1", "12345678 g"] {
            _ = line(amount, "", .half)
            _ = line(amount, "s", .double)
        }
    }

    @Test(arguments: ["2 6-oz", "1 8-oz block", "2 1-inch pieces", "1-1/2 cups", "1,000 g",
                      "1 lb, cut into 1-inch cubes", "1 piece (2-inch)"])
    func anAmountThatWouldGoWrongIsRefused(amount: String) {
        #expect(!Measure.canScale(amount))
    }

    @Test(arguments: ["2 14-oz cans", "2 cans (15 oz)", "3 cups (12 oz)", "2-3", "1/2-3/4 cup", "1 tbsp + 1 1/2 tsp",
                      "1 1/2 cups", "1 inch", "to taste"])
    func aClearAmountIsFine(amount: String) {
        #expect(Measure.canScale(amount))
    }
}
