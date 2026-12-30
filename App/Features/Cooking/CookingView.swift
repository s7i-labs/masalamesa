import SwiftData
import SwiftUI

struct CookingView: View {
    let recipe: Recipe
    /// To another recipe they've started, such as the rice beside the chili.
    let turnTo: (Recipe) -> Void
    @Environment(AppModel.self) private var app
    @Environment(AlarmKeeper.self) private var keeper
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Query private var sessions: [CookingSession]
    @Query(sort: \CookingSession.startedAt) private var allSessions: [CookingSession]
    @Query private var gatherings: [Gathering]
    @Query(sort: \KitchenTimer.end) private var timers: [KitchenTimer]
    @Environment(\.dynamicTypeSize) private var size
    /// Compact on an iPhone held sideways: the buttons go beside the steps, as the step needs the height.
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.horizontalSizeClass) private var width
    @AccessibilityFocusState private var focus: Int?
    /// The step that's lit up, which is ahead of the saved one while the list still glides there.
    @State private var shown: Int?
    /// The step they read, further on than the cooking is.
    @State private var ahead: Int?
    @State private var showsIngredients = false
    @State private var showsTimers = false
    @State private var isWriting = false
    @State private var didFail = false

    init(recipe: Recipe, ahead: Int? = nil, turnTo: @escaping (Recipe) -> Void = { _ in }) {
        self.recipe = recipe
        self.turnTo = turnTo
        _ahead = State(initialValue: ahead)
        let id = recipe.id
        _sessions = Query(filter: #Predicate { $0.recipeID == id })
        _gatherings = Query(filter: #Predicate { $0.recipeID == id })
    }

    var body: some View {
        NavigationStack {
            Group {
                if let session = sessions.first {
                    let place = place(session)
                    if height == .compact {
                        HStack(spacing: 0) {
                            steps(place, session)
                            VStack(spacing: 0) {
                                if isSplit { TimerColumn { showsTimers = true } }
                                buttons(place, session).frame(maxHeight: isSplit ? nil : .infinity, alignment: .top)
                            }
                            .frame(width: isSplit ? 290 : 260)
                        }
                    } else {
                        HStack(spacing: 0) {
                            VStack(spacing: 0) {
                                steps(place, session)
                                buttons(place, session)
                            }
                            if isWide {
                                Divider().overlay(.hairline)
                                side.frame(width: 320)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(.paper)
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    DishTitle(title: recipe.title, others: others) { turn(to: $0) }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button(.Cooking.close, systemImage: "xmark") { close() }
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button(.Cooking.timers, systemImage: "timer") { showsTimers = true }
                    if !isWide {
                        Button(.Recipes.ingredients, systemImage: "list.bullet") { showsIngredients = true }
                    }
                }
            }
            .timerBar(isShown: !isSplit && !isWide)
            .tint(.ink)
        }
        .sheet(isPresented: $showsIngredients) { IngredientSheet(recipe: recipe, gathering: gatherings.first) }
        .sheet(isPresented: $showsTimers) { TimersSheet() }
        .noteSheet(recipe, isPresented: $isWriting)
        .onAppear {
            keeper.isCooking = true
            if let session = sessions.first { _ = app.setOpen(true, session, in: context) }
        }
        // Siri went on, and reads that step out. What they were reading further on would be another one.
        .onChange(of: keeper.voiceMoves) {
            ahead = nil
            focus = sessions.first.map { CookingPlace(recipe, $0).current }
        }
        .onChange(of: ahead, initial: true) { keeper.readsAhead = ahead == nil ? nil : recipe.id }
        .onDisappear { if keeper.readsAhead == recipe.id { keeper.readsAhead = nil } }
        .task(id: moment) { await stayAwake() }
        .saveFailedAlert($didFail)
    }

    private var moment: Moment {
        Moment(swipes: sessions.first?.swipes, ahead: ahead, ends: timers.map(\.end), isActive: phase == .active)
    }

    private struct Moment: Equatable {
        let swipes: String?
        let ahead: Int?
        let ends: [Date]
        /// Coming back to the app counts too.
        let isActive: Bool
    }

    /// Until an hour after the last step or timer, so that a phone left on a step isn't flat in the morning.
    private func stayAwake() async {
        keeper.isCooking = true
        let now = app.world.now()
        let last = max(now, timers.last?.end ?? now)
        do {
            try await Task.sleep(for: .seconds(last.timeIntervalSince(now) + 3600))
            keeper.isCooking = false
        } catch {
            return // They went on, and this starts again.
        }
    }

    /// What's on the heat on one side, and what to do meanwhile on the other, on an iPhone held sideways.
    private var isSplit: Bool {
        !timers.isEmpty && !size.isAccessibilitySize && height == .compact
    }

    /// An iPad has room for the ingredients all the time.
    private var isWide: Bool {
        !size.isAccessibilitySize && width == .regular && height == .regular
    }

    /// What's on the heat, and all that goes in.
    private var side: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if timers.count > 3 { TimerStack { showsTimers = true } }
                Text(.Recipes.ingredients)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.inkSoft)
                    .accessibilityAddTraits(.isHeader)
                NoteView(recipe: recipe, place: .ingredients)
                BatchChoice(recipe: recipe, gathering: gatherings.first)
                let gathering = gatherings.first
                IngredientList(recipe: recipe, batch: recipe.batch(gathering), ticked: gathering?.names ?? [])
            }
            .padding(16)
        }
        .scrollBounceBehavior(.basedOnSize)
        // One that rings must not scroll away. More than three would leave no room for the rest.
        .safeAreaInset(edge: .top, spacing: 0) {
            if (1 ... 3).contains(timers.count) {
                TimerStack { showsTimers = true }.padding(16).background(.paper)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("side")
    }

    private func steps(_ place: CookingPlace, _ session: CookingSession) -> some View {
        StepList(
            recipe: recipe, batch: recipe.batch(gatherings.first), place: place, timers: timers, last: last(place),
            shown: $shown, focus: $focus, write: { isWriting = true },
            onRest: { go(to: $0, place, session) }
        )
    }

    /// The same as swiping, for whoever can't or doesn't want to.
    private func buttons(_ place: CookingPlace, _ session: CookingSession) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { choices(place, session) }
            VStack(spacing: 8) { choices(place, session) }
        }
        .frame(maxWidth: 620)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    @ViewBuilder private func choices(_ place: CookingPlace, _ session: CookingSession) -> some View {
        let current = shown ?? place.current
        if place.isAhead, current < last(place) {
            // The steps they only read start no timers, so the way back to the cooking is always there.
            Button(.Cooking.goToStep(number: place.doneCount + 1)) { go(to: place.doneCount, place, session) }
                .buttonStyle(MainButtonStyle(isQuiet: true))
                .keyboardShortcut(key(.upArrow))
        } else if place.current > 0 {
            Button(.Cooking.back) { go(to: max(current - 1, 0), place, session) }
                .buttonStyle(MainButtonStyle(isQuiet: true))
                .keyboardShortcut(key(.upArrow))
        }
        if place.current == place.total {
            Button(.Cooking.finish) { finish(session) }.buttonStyle(MainButtonStyle())
        } else if place.isAhead, current >= last(place) {
            Button(.Cooking.goToStep(number: place.doneCount + 1)) { go(to: place.doneCount, place, session) }
                .buttonStyle(MainButtonStyle())
        } else {
            Button(.Cooking.next) { go(to: min(current + 1, last(place)), place, session) }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut(key(.downArrow))
        }
    }

    /// Not under a sheet, where someone scrolls with the same keys: a step could go on unseen, and start its timer.
    private func key(_ key: KeyEquivalent) -> KeyboardShortcut? {
        showsTimers || showsIngredients || isWriting ? nil : KeyboardShortcut(key, modifiers: [])
    }

    /// Where the cooking is, or further on if they're looking ahead.
    private func place(_ session: CookingSession) -> CookingPlace {
        var place = CookingPlace(recipe, session)
        if let ahead, ahead > place.doneCount { place.look(at: ahead) }
        return place
    }

    /// How far the timers let the cooking be.
    private func open(_ place: CookingPlace) -> Int {
        recipe.furthest(from: place.doneCount, running: Set(recipe.ends(timers, after: app.world.now()).keys))
    }

    /// "Come to the table!" comes only after the last step, not at the end of looking ahead. On the last step it can
    /// come while a timer runs: people decide when dinner is done.
    private func last(_ place: CookingPlace) -> Int {
        let isLooking = place.isAhead || open(place) < place.total
        return isLooking && place.doneCount < place.total - 1 ? place.total - 1 : place.total
    }

    /// Reading on past a step that waits is only looking, and so is every step after it. The cooking goes on from the
    /// step it was at.
    private func go(to step: Int, _ place: CookingPlace, _ session: CookingSession) {
        let move = place.move(to: step, open: open(place))
        if let cook = move.cook { didFail = !app.go(to: cook, recipe, session, in: context) }
        ahead = move.look
        focus = step
    }

    private var others: [Recipe] {
        allSessions.filter { $0.recipeID != recipe.id && !$0.isOld(now: app.world.now()) }
            .compactMap { RecipeBook.recipe($0.recipeID) }
    }

    /// Both stay where they are. After quitting, the app opens on the one they looked at last.
    private func turn(to other: Recipe) {
        if let session = sessions.first { _ = app.setOpen(false, session, in: context) }
        turnTo(other)
    }

    /// Even if it can't be saved: they'd only see the steps again next time.
    private func close() {
        if let session = sessions.first { _ = app.setOpen(false, session, in: context) }
        dismiss()
    }

    private func finish(_ session: CookingSession) {
        didFail = !app.finish(session, in: context)
        if !didFail { dismiss() }
    }
}
