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
                    Bunting().padding(.horizontal, -20)
                    keepCooking
                    choice
                    recipes
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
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

    private var choice: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { choices }
            VStack(alignment: .leading, spacing: 10) { choices }
        }
    }

    @ViewBuilder private var choices: some View {
        ChoiceButton(title: .Recipes.all, symbol: "square.grid.2x2", isChosen: !showsFavorites) {
            showsFavorites = false
        }
        ChoiceButton(title: .Recipes.favorites, symbol: "heart.fill", isChosen: showsFavorites) {
            showsFavorites = true
        }
    }

    @ViewBuilder private var recipes: some View {
        let loved = Set(favorites.map(\.recipeID))
        let shown = RecipeBook.recipes.filter { !showsFavorites || loved.contains($0.id) }
        if shown.isEmpty {
            VStack(spacing: 10) {
                Sherito()
                Text(.Recipes.noFavorites).font(.title2.bold()).fontDesign(.serif).foregroundStyle(.ink)
                Text(.Recipes.noFavoritesText).foregroundStyle(.inkSoft)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 18, alignment: .top)], spacing: 18) {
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
    let symbol: String
    let isChosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label { Text(title) } icon: { Image(systemName: symbol) }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isChosen ? Color.masa : .ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .background(isChosen ? Color.coriander : .paperRaised, in: .capsule)
                .overlay { Capsule().strokeBorder(isChosen ? Color.coriander : .hairline) }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private struct RecipeCard: View {
    let recipe: Recipe
    let isFavorite: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeArt(look: recipe.look).frame(height: 116)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(recipe.title)
                        .font(.title3.bold())
                        .fontDesign(.serif)
                        .foregroundStyle(.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if isFavorite {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.danger)
                            .accessibilityLabel(.Recipes.favorite)
                    }
                }
                Text(recipe.summary).font(.subheadline).foregroundStyle(.inkSoft)
                RecipeTime(minutes: recipe.minutes).font(.subheadline.weight(.semibold)).foregroundStyle(.ink)
                Text(recipe.labels.facts.map { String(localized: $0) }.joined(separator: " · "))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.accent)
                Text(recipe.labels.allergenLine).font(.footnote).foregroundStyle(.inkSoft)
                if recipe.sample { SampleMark() }
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.paperRaised)
        .clipShape(.rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.hairline) }
        .contentShape(.rect(cornerRadius: 22))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

struct RecipeTime: View {
    let minutes: Int

    var body: some View {
        let time = Duration.seconds(minutes * 60)
        Label {
            Text(time.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
                .accessibilityLabel(Text(time.formatted(.units(allowed: [.hours, .minutes], width: .wide))))
        } icon: {
            Image(systemName: "clock").accessibilityHidden(true)
        }
    }
}

struct SampleMark: View {
    var body: some View {
        Text(.Recipes.sample)
            .font(.caption.bold())
            .foregroundStyle(.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .overlay { Capsule().strokeBorder(.inkSoft) }
    }
}
