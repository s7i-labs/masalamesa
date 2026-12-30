import SwiftData
import SwiftUI

/// What goes into a recipe, in the batch they make, to tick off.
struct IngredientList: View {
    let recipe: Recipe
    let batch: Batch
    let ticked: Set<String>
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @State private var didFail = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(recipe.ingredients, id: \.name) { ingredient in
                IngredientTick(
                    ingredient: ingredient.scaled(batch, app.units),
                    isTicked: ticked.contains(ingredient.name)
                ) { didFail = !app.tick(ingredient, of: recipe, in: context) }
            }
        }
        .saveFailedAlert($didFail)
    }
}

/// How much of it they make. Guests can also turn up while it's cooking.
struct BatchChoice: View {
    let recipe: Recipe
    let gathering: Gathering?
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @State private var didFail = false

    var body: some View {
        let batch = recipe.batch(gathering)
        VStack(alignment: .leading, spacing: 10) {
            let choices = Batch.choices(serves: recipe.serves)
            // Two rows at the largest text.
            ViewThatFits(in: .horizontal) {
                row(choices, batch)
                VStack(alignment: .leading, spacing: 8) {
                    row(Array(choices.prefix(3)), batch)
                    row(Array(choices.dropFirst(3)), batch)
                }
            }
            if batch != .whole { Text(.Recipes.batchNote).font(.footnote).foregroundStyle(.inkSoft) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .saveFailedAlert($didFail)
    }

    private func row(_ choices: [Batch], _ batch: Batch) -> some View {
        HStack(spacing: 8) {
            ForEach(choices, id: \.self) { choice in
                ChoiceButton(title: choice.title, isChosen: choice == batch) {
                    didFail = !app.setBatch(choice, of: recipe, in: context)
                }
                .fixedSize()
                .accessibilityLabel(choice.spoken)
                // Voice Control goes by what people see.
                .accessibilityInputLabels([Text(choice.title), Text(choice.spoken)])
                .accessibilityValue(.Recipes.serves(count: choice.serves(recipe.serves)))
            }
        }
    }
}

/// All of it at once, over the step they're on.
struct IngredientSheet: View {
    let recipe: Recipe
    let gathering: Gathering?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    NoteView(recipe: recipe, place: .ingredients)
                    BatchChoice(recipe: recipe, gathering: gathering)
                    IngredientList(recipe: recipe, batch: recipe.batch(gathering), ticked: gathering?.names ?? [])
                }
                .padding(20)
            }
            .background(.paper)
            .navigationTitle(.Recipes.ingredients)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.Recipes.readyClose, systemImage: "xmark") { dismiss() }
                }
            }
            // One that rings while this covers the steps can still be seen and stopped.
            .timerBar()
            .tint(.ink)
        }
        .presentationDetents([.medium, .large])
    }
}

/// An ingredient to tick off once it's on the counter.
private struct IngredientTick: View {
    let ingredient: Recipe.Ingredient
    let isTicked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: isTicked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isTicked ? Color.ink : .inkSoft)
                    .accessibilityHidden(true)
                IngredientLine(ingredient: ingredient)
            }
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isTicked ? [.isToggle, .isSelected] : .isToggle)
        .accessibilityIdentifier(isTicked ? "ticked" : "")
    }
}

/// How much of what, such as "3 tbsp butter".
struct IngredientLine: View {
    let ingredient: Recipe.Ingredient
    var isQuiet = false

    var body: some View {
        // swiftlint:disable:next hardcoded_text - only the recipe's own words
        Text("\(Text(Units.fractions(ingredient.amount)).bold()) \(ingredient.name)")
            .foregroundStyle(isQuiet ? Color.inkSoft : .ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
