import SwiftData
import SwiftUI

enum RecipeChoice {
    case all, favorites, vegetarian
}

struct RecipesView: View {
    @Environment(AppModel.self) private var app
    @Environment(AlarmKeeper.self) private var keeper
    @Query private var favorites: [Favorite]
    @Query(sort: \CookingSession.startedAt, order: .reverse) private var sessions: [CookingSession]
    @Environment(\.dynamicTypeSize) private var size
    @State var choice = RecipeChoice.all
    /// What came of the refresh button.
    @State var refreshed: RecipeBook.Result?
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    /// When they last came back to the app. Yesterday's cooking is over by then.
    @State private var openedAt: Date?
    @State private var cooking: Recipe?
    /// The step to read first, if it's further on than the cooking.
    @State private var ahead: Int?
    @State private var isCooking = false
    @State private var didFail = false
    @State var path: [String] = []
    /// Only when the app starts, not each time the tab is shown.
    @State private var hasOpened = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    keepCooking
                    choices
                    recipes
                }
                .padding(20)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            }
            .background(.paper)
            .navigationTitle(.Recipes.title)
            .refreshesRecipes($refreshed)
            .navigationDestination(for: String.self) { id in
                if let recipe = RecipeBook.recipe(id) {
                    RecipeDetailView(recipe: recipe) { cook(recipe, ahead: $0) }
                } else {
                    // Taken off the website while it was open.
                    Placeholder(title: .Recipes.gone, symbol: "book.closed", text: .Recipes.goneText)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.paper)
                }
            }
            .timerBar()
        }
        // Turning to another dish doesn't end it, so this decides when the screen may go dark again.
        .fullScreenCover(isPresented: $isCooking, onDismiss: ended, content: { [cooking, ahead] in
            if let cooking { CookingView(recipe: cooking, ahead: ahead) { cook($0) }.id(cooking.id) }
        })
        .saveFailedAlert($didFail)
        .onChange(of: phase) { if phase == .active { openedAt = app.world.now() } }
        .onAppear {
            guard !hasOpened else { return }
            hasOpened = true
            if let recipe = app.recipeToReopen(sessions) { cook(recipe) }
        }
    }

    private func ended() {
        keeper.isCooking = false
    }

    /// Someone in the middle of cooking needs this first.
    @ViewBuilder private var keepCooking: some View {
        let now = openedAt ?? app.world.now()
        // The one they looked at last comes first, and only that one is red.
        let started = sessions.filter { !$0.isOld(now: now) }.sorted { $0.openedAt > $1.openedAt }
            .compactMap { RecipeBook.recipe($0.recipeID) }
        ForEach(started) { recipe in
            Button {
                // The app may have stayed open for days, and then it starts from the top.
                didFail = !app.startCooking(recipe, in: context)
                if !didFail { cook(recipe) }
            } label: {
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
            .buttonStyle(MainButtonStyle(isQuiet: recipe != started.first))
        }
    }

    /// Closing the steps shows the recipe, with the step they're on. It's there at once: sliding in behind the steps
    /// while they open once closed them again. Also from one dish to another, with the steps open.
    private func cook(_ recipe: Recipe, ahead: Int? = nil) {
        var atOnce = Transaction()
        atOnce.disablesAnimations = true
        withTransaction(atOnce) { path = [recipe.id] }
        cooking = recipe
        self.ahead = ahead
        isCooking = true
    }

    /// As many as fit, but the largest text needs the whole width.
    private var columns: [GridItem] {
        size.isAccessibilitySize
            ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 320), spacing: 12, alignment: .top)]
    }

    private var choices: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { choiceButtons }
            VStack(alignment: .leading, spacing: 10) { choiceButtons }
        }
    }

    @ViewBuilder private var choiceButtons: some View {
        ChoiceButton(title: .Recipes.all, isChosen: choice == .all) { choice = .all }
        ChoiceButton(title: .Recipes.favorites, isChosen: choice == .favorites) { choice = .favorites }
        if RecipeBook.recipes.contains(where: { $0.labels.diet != nil }) {
            ChoiceButton(title: .Recipes.onlyVegetarian, isChosen: choice == .vegetarian) { choice = .vegetarian }
        }
    }

    @ViewBuilder private var recipes: some View {
        let loved = Set(favorites.map(\.recipeID))
        let shown = RecipeBook.recipes.filter {
            switch choice {
            case .all: true
            case .favorites: loved.contains($0.id)
            case .vegetarian: $0.labels.diet != nil
            }
        }
        if shown.isEmpty, choice == .favorites {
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

struct ChoiceButton: View {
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
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if isFavorite {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.accent)
                            .accessibilityLabel(.Recipes.favorite)
                    }
                }
                Text(recipe.summary).font(.subheadline).foregroundStyle(.inkSoft)
                VStack(alignment: .leading, spacing: 2) {
                    facts.foregroundStyle(.ink)
                    Text(recipe.labels.allergenLine).foregroundStyle(.ink)
                }
                .font(.footnote)
                // Never cut short: someone may not eat what the end of the line names.
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            }
        }
        .padding(16)
        // As tall as the tallest beside it.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.paperRaised, in: .rect(cornerRadius: 16))
        .contentShape(.rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// Such as "40 min · Vegetarian · Has gluten". If that's too long, the time gets its own line, so that no line
    /// starts or ends with a dot. The largest text takes several lines anyway.
    @ViewBuilder private var facts: some View {
        let time = RecipeTime.words(recipe.minutes)
        let labels = recipe.labels.facts.map { String(localized: $0) }
        let sample = recipe.sample ? [String(localized: .Recipes.sample)] : []
        if size.isAccessibilitySize {
            line([time] + labels + sample)
        } else {
            ViewThatFits(in: .horizontal) {
                line([time] + labels + sample)
                VStack(alignment: .leading, spacing: 2) {
                    line([time] + sample)
                    if !labels.isEmpty { line(labels) }
                }
            }
        }
    }

    private func line(_ parts: [String]) -> Text {
        Text(verbatim: parts.joined(separator: " · "))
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
