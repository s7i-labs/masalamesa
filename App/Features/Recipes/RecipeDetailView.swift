import SwiftData
import SwiftUI

struct RecipeDetailView: View {
    let recipe: Recipe
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var size
    @Query private var favorites: [Favorite]
    @Query private var sessions: [CookingSession]
    @State private var isCooking = false
    @State private var didFail = false

    init(recipe: Recipe) {
        self.recipe = recipe
        let id = recipe.id
        _favorites = Query(filter: #Predicate { $0.recipeID == id })
        _sessions = Query(filter: #Predicate { $0.recipeID == id })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                heading
                labels
                ingredients
                steps(.Recipes.prep, recipe.prep, from: 1)
                steps(.Recipes.cook, recipe.cook, from: recipe.prep.count + 1)
            }
            .padding(20)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background(.paper)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(
                favorites.isEmpty ? .Recipes.addFavorite : .Recipes.removeFavorite,
                systemImage: favorites.isEmpty ? "heart" : "heart.fill"
            ) {
                didFail = !app.toggleFavorite(recipe, in: context)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                TimerBar()
                Button(sessions.isEmpty ? .Recipes.startCooking : .Recipes.keepCooking) {
                    isCooking = app.startCooking(recipe, in: context)
                    didFail = !isCooking
                }
                .buttonStyle(MainButtonStyle())
                .frame(maxWidth: 660)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("bottom-bar")
            .background(.paper)
        }
        .fullScreenCover(isPresented: $isCooking) { CookingView(recipe: recipe) }
        .saveFailedAlert($didFail)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !size.isAccessibilitySize { RecipeMark(look: recipe.look, side: 64) }
            Text(recipe.title)
                .font(.largeTitle.bold())
                .fontDesign(.serif)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            Text(recipe.summary).foregroundStyle(.inkSoft)
            factsLayout { facts }
                .font(.headline)
                .foregroundStyle(.ink)
            if recipe.sample {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "info.circle").accessibilityHidden(true)
                    Text(.Recipes.sampleNote)
                }
                .font(.subheadline)
                .foregroundStyle(.ink)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.paperRaised, in: .rect(cornerRadius: 14))
            }
        }
    }

    private var factsLayout: AnyLayout {
        size.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 20))
    }

    @ViewBuilder private var facts: some View {
        RecipeTime(minutes: recipe.minutes)
        Label { Text(.Recipes.serves(count: recipe.serves)) } icon: {
            Image(systemName: "person.2").accessibilityHidden(true)
        }
    }

    private var labels: some View {
        RecipeSection(title: .Recipes.allergens) {
            Text(recipe.labels.facts.map { String(localized: $0) }.joined(separator: " · "))
                .font(.headline)
                .foregroundStyle(.ink)
            if recipe.labels.allergens.isEmpty {
                Text(.Recipes.noAllergens).foregroundStyle(.ink)
            }
            ForEach(recipe.labels.allergens, id: \.content) { allergen in
                Text(allergen.line).foregroundStyle(.ink)
            }
            Text(.Recipes.allergenNote).font(.footnote).foregroundStyle(.inkSoft)
        }
    }

    private var ingredients: some View {
        RecipeSection(title: .Recipes.ingredients) {
            ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { _, ingredient in
                IngredientLine(ingredient: ingredient)
            }
        }
    }

    @ViewBuilder private func steps(
        _ title: LocalizedStringResource, _ steps: [Recipe.Step], from first: Int
    ) -> some View {
        if !steps.isEmpty {
            RecipeSection(title: title) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text((first + index).formatted()).bold().foregroundStyle(.inkSoft)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(step.text).foregroundStyle(.ink)
                            if let timer = step.timer { StepTimerLabel(timer: timer).foregroundStyle(.inkSoft) }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if let ready = step.ready { ReadyButton(ready: ready) }
                }
            }
        }
    }
}

extension Recipe.StepTimer {
    /// Such as "Paneer, 8 min".
    var label: String {
        let time = Duration.seconds(minutes * 60)
        return String(localized: .Recipes.timer(
            name: name, time: time.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
        ))
    }
}

/// How much of what, such as "3 tbsp butter".
struct IngredientLine: View {
    let ingredient: Recipe.Ingredient

    var body: some View {
        // swiftlint:disable:next hardcoded_text - only the recipe's own words
        Text("\(Text(ingredient.amount).bold()) \(ingredient.name)")
            .foregroundStyle(.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A timer that a step brings with it, such as "Paneer, 8 min".
struct StepTimerLabel: View {
    let timer: Recipe.StepTimer

    var body: some View {
        Label {
            Text(timer.label)
        } icon: {
            Image(systemName: "timer")
        }
        .font(.subheadline.weight(.semibold))
    }
}

private struct RecipeSection<Content: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title2.bold())
                .fontDesign(.serif)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
