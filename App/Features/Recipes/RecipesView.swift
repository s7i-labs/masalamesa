import SwiftData
import SwiftUI

struct RecipesView: View {
    @Environment(AppModel.self) private var app
    @Query private var favorites: [Favorite]
    @Query(sort: \CookingSession.startedAt, order: .reverse) private var sessions: [CookingSession]
    @Environment(\.dynamicTypeSize) private var size
    @State var showsFavorites = false
    @State private var cooking: Recipe?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    keepCooking
                    choice
                    recipes
                }
                .padding(20)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            }
            .background(.paper)
            .navigationTitle(.Recipes.title)
            .navigationDestination(for: String.self) { id in
                if let recipe = RecipeBook.recipe(id) { RecipeDetailView(recipe: recipe) }
            }
            .timerBar()
        }
        .fullScreenCover(item: $cooking) { CookingView(recipe: $0) }
    }

    /// Someone in the middle of cooking needs this first.
    @ViewBuilder private var keepCooking: some View {
        let started = sessions.compactMap { RecipeBook.recipe($0.recipeID) }
        ForEach(started) { recipe in
            Button { cooking = recipe } label: {
                HStack(spacing: 12) {
                    if !size.isAccessibilitySize {
                        Image(systemName: "frying.pan.fill").accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(.Recipes.keepCooking).font(.subheadline)
                        Text(recipe.title)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !size.isAccessibilitySize {
                        Image(systemName: "chevron.forward").accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(MainButtonStyle())
        }
    }

    /// As many as fit, but the largest text needs the whole width.
    private var columns: [GridItem] {
        size.isAccessibilitySize
            ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 320), spacing: 12, alignment: .top)]
    }

    private var choice: some View {
        let layout = size.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout { choices }
    }

    @ViewBuilder private var choices: some View {
        ChoiceButton(title: .Recipes.all, isChosen: !showsFavorites) {
            showsFavorites = false
        }
        ChoiceButton(title: .Recipes.favorites, isChosen: showsFavorites) {
            showsFavorites = true
        }
    }

    @ViewBuilder private var recipes: some View {
        let loved = Set(favorites.map(\.recipeID))
        let shown = RecipeBook.recipes.filter { !showsFavorites || loved.contains($0.id) }
        if shown.isEmpty {
            Placeholder(title: .Recipes.noFavorites, symbol: "heart", text: .Recipes.noFavoritesText)
        } else {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(shown) { recipe in
                    NavigationLink(value: recipe.id) {
                        RecipeCard(recipe: recipe, isFavorite: loved.contains(recipe.id))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct ChoiceButton: View {
    let title: LocalizedStringResource
    let isChosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isChosen ? Color.paper : .ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .background(isChosen ? Color.ink : .paperRaised, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private struct RecipeCard: View {
    let recipe: Recipe
    let isFavorite: Bool

    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            if !size.isAccessibilitySize { RecipeMark(look: recipe.look) }
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(recipe.title)
                        .font(.title3.bold())
                        .fontDesign(.serif)
                        .foregroundStyle(.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if isFavorite {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.accent)
                            .accessibilityLabel(.Recipes.favorite)
                    }
                }
                Text(recipe.summary).font(.subheadline).foregroundStyle(.inkSoft)
                VStack(alignment: .leading, spacing: 2) {
                    Text(facts).foregroundStyle(.ink)
                    Text(recipe.labels.allergenLine).foregroundStyle(.ink)
                }
                .font(.footnote)
                // Never cut short: someone may not eat what the end of the line names.
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.paperRaised, in: .rect(cornerRadius: 16))
        .contentShape(.rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// Such as "40 min · Vegetarian · Has gluten", in one quiet line.
    private var facts: String {
        let sample = recipe.sample ? [String(localized: .Recipes.sample)] : []
        return ([RecipeTime.words(recipe.minutes)] + recipe.labels.facts.map { String(localized: $0) } + sample)
            .joined(separator: " · ")
    }
}

struct RecipeTime: View {
    let minutes: Int

    var body: some View {
        Label {
            Text(Self.words(minutes))
        } icon: {
            Image(systemName: "clock").accessibilityHidden(true)
        }
    }

    static func words(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}
