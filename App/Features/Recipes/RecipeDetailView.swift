import SwiftData
import SwiftUI

struct RecipeDetailView: View {
    let recipe: Recipe
    /// Opens the steps, which belong to the list: they can turn to another recipe, and then this one isn't behind them.
    /// With the step to read first, if it's further on than the cooking.
    let cook: (Int?) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var size
    @Query private var favorites: [Favorite]
    @Query private var saved: [CookingSession]
    @Query private var gatherings: [Gathering]
    @Query private var cooked: [CookedRecipe]
    @State private var isWriting = false
    @State private var showsTimers = false
    @State private var hasScrolled = false
    @State private var didFail = false

    init(recipe: Recipe, cook: @escaping (Int?) -> Void = { _ in }) {
        self.recipe = recipe
        self.cook = cook
        let id = recipe.id
        _favorites = Query(filter: #Predicate { $0.recipeID == id })
        _saved = Query(filter: #Predicate { $0.recipeID == id })
        _gatherings = Query(filter: #Predicate { $0.recipeID == id })
        _cooked = Query(filter: #Predicate { $0.recipeID == id })
    }

    var body: some View {
        ScrollViewReader { reader in
            overview
                .onChange(of: place?.current) {
                    hasScrolled = false
                    showPlace(reader)
                }
                // The first time, the recipe gets its size in a few rounds.
                .onScrollGeometryChange(for: CGSize.self) {
                    CGSize(width: $0.contentSize.height, height: $0.visibleRect.height)
                } action: { _, _ in showPlace(reader) }
                .onScrollPhaseChange { _, phase in if phase == .interacting { hasScrolled = true } }
        }
        .background(.paper)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu(.Recipes.share, systemImage: "square.and.arrow.up") {
                ShareLink(item: recipe.words(batch, app.units), subject: Text(recipe.title)) {
                    Label(.Recipes.shareText, systemImage: "text.bubble")
                }
                Button(.Recipes.print, systemImage: "printer") {
                    app.world.print(recipe.title, recipe.page(batch, app.units))
                }
            }
            Button(
                favorites.isEmpty ? .Recipes.addFavorite : .Recipes.removeFavorite,
                systemImage: favorites.isEmpty ? "heart" : "heart.fill"
            ) {
                didFail = !app.toggleFavorite(recipe, in: context)
            }
        }
        .safeAreaInset(edge: .bottom) { bottom }
        .sheet(isPresented: $showsTimers) { TimersSheet() }
        .noteSheet(recipe, isPresented: $isWriting)
        .saveFailedAlert($didFail)
    }

    /// Until they scroll away from it themselves.
    private func showPlace(_ reader: ScrollViewProxy) {
        if let place, !hasScrolled { reader.scrollTo(StepRow.Anchor(index: place.current), anchor: .center) }
    }

    private var sessions: [CookingSession] {
        saved.filter { !$0.isOld(now: app.world.now()) }
    }

    /// Where they are, if they've started.
    private var place: CookingPlace? {
        sessions.first.map { CookingPlace(recipe, $0) }
    }

    private var overview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                heading
                NoteView(recipe: recipe, place: .top) { isWriting = true }
                ingredients
                labels
                steps(.Recipes.prep, recipe.prep, from: 0)
                steps(.Recipes.cook, recipe.cook, from: recipe.prep.count)
                NoteView(recipe: recipe, place: .bottom) { isWriting = true }
            }
            .padding(20)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
    }

    private var bottom: some View {
        VStack(spacing: 0) {
            TimerBar { showsTimers = true }
            Button(sessions.isEmpty ? .Recipes.startCooking : .Recipes.keepCooking) {
                didFail = !app.startCooking(recipe, in: context)
                if !didFail { cook(nil) }
            }
            .buttonStyle(MainButtonStyle())
            .frame(maxWidth: 660)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pinned-bar")
        .background(.paper)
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
            // The details come after the ingredients.
            VStack(alignment: .leading, spacing: 2) {
                Text(recipe.labels.facts.map { String(localized: $0) }.joined(separator: " · "))
                Text(recipe.labels.allergenLine)
            }
            .foregroundStyle(.ink)
            if let cooked = cooked.first {
                Text(cooked.line(app.world.calendar())).font(.subheadline).foregroundStyle(.inkSoft)
            }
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
        Label { Text(.Recipes.serves(count: batch.serves(recipe.serves))) } icon: {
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
            BatchChoice(recipe: recipe, gathering: gathering)
            IngredientList(recipe: recipe, batch: batch, ticked: ticked)
            shoppingList
        }
    }

    /// Goes wherever they keep their list, such as Reminders or a message.
    @ViewBuilder private var shoppingList: some View {
        let list = recipe.shoppingList(batch, app.units, without: ticked)
        let isWhole = list.count == recipe.ingredients.count
        if !list.isEmpty {
            ShareLink(item: list.joined(separator: "\n"), subject: Text(recipe.title)) {
                Label(isWhole ? .Recipes.sendList : .Recipes.sendRest(count: list.count), systemImage: "cart")
                    .frame(minHeight: 44)
            }
            .bold()
            .tint(.accent)
            if isWhole { Text(.Recipes.sendNote).font(.footnote).foregroundStyle(.inkSoft) }
        }
    }

    private var gathering: Gathering? {
        gatherings.first { !$0.isForgotten(isCooking: !sessions.isEmpty, now: app.world.now()) }
    }

    private var ticked: Set<String> {
        let isCooking = !sessions.isEmpty
        return gathering.flatMap { $0.isOld(isCooking: isCooking, now: app.world.now()) ? nil : $0.names } ?? []
    }

    private var batch: Batch {
        recipe.batch(gathering)
    }

    /// Back to one they've done, or a look at one further on. That starts no timers.
    private func open(_ index: Int, _ session: CookingSession) {
        if session.isOld(now: app.world.now()) {
            // The recipe has been open since yesterday. The button starts it from the top too.
            didFail = !app.startCooking(recipe, in: context)
            if !didFail { cook(nil) }
            return
        }
        let done = CookingPlace(recipe, session).doneCount
        if index <= done { didFail = !app.go(to: index, recipe, session, in: context) }
        if !didFail { cook(index > done ? index : nil) }
    }

    @ViewBuilder private func steps(
        _ title: LocalizedStringResource, _ steps: [Recipe.Step], from first: Int
    ) -> some View {
        if !steps.isEmpty {
            RecipeSection(title: title) {
                ForEach(Array(steps.enumerated()), id: \.offset) { offset, step in
                    let index = first + offset
                    let row = StepRow(
                        step: step, amounts: recipe.ingredients(for: step).map { $0.scaled(batch, app.units) },
                        number: index + 1, isHere: place?.current == index,
                        isDone: index < place?.doneCount ?? 0
                    )
                    if let session = sessions.first {
                        // Only once they've started, or reading would start the cooking.
                        Button { open(index, session) } label: { row.contentShape(.rect) }
                            .buttonStyle(.plain)
                            .accessibilityHint(.Recipes.openStep)
                            .id(StepRow.Anchor(index: index))
                    } else {
                        row
                    }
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

/// A step in the overview. The one they're on stands out, and the ones that are done step back.
private struct StepRow: View {
    /// Not a bare number, as the ingredients are numbered too.
    struct Anchor: Hashable { let index: Int }

    let step: Recipe.Step
    let amounts: [Recipe.Ingredient]
    let number: Int
    let isHere: Bool
    let isDone: Bool
    @Environment(AppModel.self) private var app
    @ScaledMetric private var markWidth = 20.0

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Group {
                if isDone, !isHere {
                    Image(systemName: "checkmark").accessibilityLabel(.Recipes.stepDone)
                } else {
                    Text(number.formatted())
                }
            }
            .bold()
            .foregroundStyle(isHere ? Color.ink : .inkSoft)
            .frame(minWidth: markWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                if isHere { Text(.Recipes.youAreHere).font(.subheadline.bold()).foregroundStyle(.ink) }
                Text(Units.fractions(app.units.text(step.text)))
                    .foregroundStyle(isDone && !isHere ? Color.inkSoft : .ink)
                // The same as while cooking, for whoever reads it all first.
                Group {
                    if !amounts.isEmpty {
                        Text(Units.fractions(amounts.map { "\($0.amount) \($0.name)" }.joined(separator: ", ")))
                    }
                    if let timer = step.timer { StepTimerLabel(timer: timer) }
                    ForEach(step.timer?.checks ?? [], id: \.name) { check in
                        Text(.Recipes.checkAfter(time: RecipeTime.words(check.minutes), name: check.name))
                    }
                    if let reminder = step.reminder { Text(app.units.text(reminder)) }
                }
                .font(.subheadline)
                .foregroundStyle(.inkSoft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        // The tint reaches a little past the text, which stays in line with the other steps.
        .background {
            if isHere {
                RoundedRectangle(cornerRadius: 12).fill(.highlight).padding(.horizontal, -10).padding(.vertical, -6)
            }
        }
    }
}

extension Batch {
    var title: LocalizedStringResource {
        switch self {
        case .half: .Recipes.batchHalf
        case .whole: .Recipes.batchWhole
        case .more: .Recipes.batchMore
        case .double: .Recipes.batchDouble
        case .triple: .Recipes.batchTriple
        }
    }

    var label: String {
        String(localized: title)
    }

    var spoken: LocalizedStringResource {
        switch self {
        case .half: .Recipes.batchHalfSpoken
        case .whole: .Recipes.batchWholeSpoken
        case .more: .Recipes.batchMoreSpoken
        case .double: .Recipes.batchDoubleSpoken
        case .triple: .Recipes.batchTripleSpoken
        }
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
