import Testing
@testable import MasalaMesa

struct UnitsTests {
    private func line(_ amount: String, _ name: String, _ batch: Batch) -> String {
        let new = Recipe.Ingredient(amount: amount, name: name, contains: []).scaled(batch, .metric)
        return "\(new.amount) \(new.name)"
    }

    @Test(arguments: [
        ("3 cups (12 oz)", "170 g", "340 g", "680 g"),
        ("1/3 cup", "40 ml", "80 ml", "160 ml"),
        ("3 cups", "360 ml", "720 ml", "1.45 l"),
        ("1 lb", "230 g", "450 g", "910 g"),
        ("2 lb", "450 g", "910 g", "1.8 kg"),
        ("1/2 oz", "7 g", "14 g", "30 g"),
        ("2-3 cups (8-12 oz)", "240-360 ml (110-170 g)", "480-720 ml (230-340 g)", "960 ml-1.45 l (450-680 g)"),
        ("2-3 cups", "240-360 ml", "480-720 ml", "960 ml-1.45 l"),
        ("3 tbsp", "1 tbsp + 1 1/2 tsp", "3 tbsp", "6 tbsp"),
        ("2 cans (15 oz)", "1 can (430 g)", "2 cans (430 g)", "4 cans (430 g)"),
        ("4 cloves", "2 cloves", "4 cloves", "8 cloves"),
        ("to taste", "to taste", "to taste", "to taste"),
        ("1 cup plus 2 tbsp", "120 ml plus 1 tbsp", "240 ml plus 2 tbsp", "480 ml plus 4 tbsp"),
    ]) func amounts(_ amount: String, _ half: String, _ whole: String, _ double: String) {
        #expect(line(amount, "food", .half) == half + " food")
        #expect(line(amount, "food", .whole) == whole + " food")
        #expect(line(amount, "food", .double) == double + " food")
    }

    @Test func namesAndSteps() {
        #expect(line("2", "salmon fillets, 6 oz each", .whole) == "2 salmon fillets, 170 g each")
        let texts = [
            ("Turn the oven on to 375°F.", "Turn the oven on to 190°C."),
            ("Bake at 350-400°F.", "Bake at 180-200°C."),
            ("Warm the milk to 110°F.", "Warm the milk to 43°C."),
            ("Cut into 1-inch cubes, 1/2 inch thick.", "Cut into 2.5 cm cubes, 13 mm thick."),
            ("Slice it 1/4 inch thick.", "Slice it 6 mm thick."),
            ("Use a 9x13-inch dish.", "Use a 23x33 cm dish."),
            ("Roll to 2 to 3 inches, or 1-1/2 inches.", "Roll to 5 to 7.5 cm, or 4 cm."),
            ("Buy 3-4 pounds, or 2-3 oz each.", "Buy 1.35-1.8 kg, or 55-85 g each."),
            ("Add 1 cup water, and 1 cupcake.", "Add 240 ml water, and 1 cupcake."),
            ("Bake at 350° to 400°F, or 375 degrees F.", "Bake at 180 to 200°C, or 190°C."),
            // The least that's safe for eggs is never less.
            ("Cook the eggs to 160°F.", "Cook the eggs to 72°C."),
            ("Boil the syrup to 235°F.", "Boil the syrup to 113°C."),
            ("Simmer for 20 minutes.", "Simmer for 20 minutes."),
        ]
        for (written, metric) in texts {
            #expect(Units.metric.text(written) == metric)
            #expect(Units.asWritten.text(written) == written)
        }
    }

    /// The FDA's temperatures are the least that's safe, so never rounded down.
    @Test func meatIsNeverCooler() {
        #expect(Recipe.Ready.allCases.map(\.celsius) == [74, 72, 63, 63])
    }

    @Test func nothingInTheBookIsLeftInCups() {
        for recipe in RecipeBook.bundled.recipes {
            let words = recipe.ingredients.map { $0.scaled(.half, .metric) }.flatMap { [$0.amount, $0.name] }
                + recipe.steps.map { $0.shown(in: .metric).text }
            for text in words { #expect(!text.contains(/\d[ -]?(cup|oz|lb|°F|inch)/), "\(text)") }
        }
    }

    @Test func fractionsAreEasyToRead() {
        #expect(Units.fractions("1 1/2 cups") == "1½ cups")
        #expect(Units.fractions("1/2-inch strips, 3/4 cup") == "½-inch strips, ¾ cup")
        #expect(Units.fractions("2 cups (8 oz)") == "2 cups (8 oz)")
        #expect(Units.fractions("1-1/2 inches, 1/2-1 cup") == "1½ inches, ½-1 cup")
        #expect(Units.fractions("3/16 inch") == "3/16 inch")
    }
}
