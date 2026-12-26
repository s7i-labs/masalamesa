import SwiftData
import SwiftUI

struct CookingView: View {
    let recipe: Recipe
    @Environment(AppModel.self) private var app
    @Environment(AlarmKeeper.self) private var keeper
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var sessions: [CookingSession]
    @Environment(\.dynamicTypeSize) private var size
    @AccessibilityFocusState private var isOnCard: Bool
    @State private var didFail = false

    init(recipe: Recipe) {
        self.recipe = recipe
        let id = recipe.id
        _sessions = Query(filter: #Predicate { $0.recipeID == id })
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let session = sessions.first {
                    let deck = CookingDeck(recipe, session)
                    if let step = deck.current {
                        card(step, deck, session)
                        buttons(deck, session)
                    } else {
                        finished(session)
                    }
                }
            }
            .frame(maxWidth: 660)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.paper)
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.Cooking.close, systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(.Cooking.undo, systemImage: "arrow.uturn.backward", action: undo)
                        .disabled(sessions.first?.swipes.isEmpty ?? true)
                }
            }
            .timerBar()
        }
        .onAppear { keeper.isCooking = true }
        .onDisappear { keeper.isCooking = false }
        .saveFailedAlert($didFail)
    }

    private func card(_ step: Int, _ deck: CookingDeck, _ session: CookingSession) -> some View {
        SwipeCard(canPutOff: deck.canPutOff) { swipe($0, session) } content: {
            StepCard(recipe: recipe, index: step, deck: deck)
        }
        // A new card starts in the middle, wherever the last one went.
        .id(session.swipes)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken(recipe.steps[step], isPrep: step < deck.prepCount, deck)))
        .accessibilityIdentifier("step")
        .accessibilityFocused($isOnCard)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    /// The whole card in one go, the step itself first.
    private func spoken(_ step: Recipe.Step, isPrep: Bool, _ deck: CookingDeck) -> String {
        let progress: LocalizedStringResource = isPrep
            ? .Cooking.prepStep(done: deck.doneCount, total: deck.total)
            : .Cooking.cookStep(done: deck.doneCount, total: deck.total)
        let timer = step.timer.map { [$0.label, String(localized: .Cooking.timerStarts)] } ?? []
        return ([step.text] + timer + [String(localized: progress)]).joined(separator: "\n")
    }

    /// The same as swiping, for whoever can't or doesn't want to.
    private func buttons(_ deck: CookingDeck, _ session: CookingSession) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { choices(deck, session) }
            VStack(spacing: 8) { choices(deck, session) }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }

    @ViewBuilder private func choices(_ deck: CookingDeck, _ session: CookingSession) -> some View {
        if deck.canPutOff {
            Button { swipe(.later, session) } label: { choice(.Cooking.later, "arrow.left") }
                .buttonStyle(MainButtonStyle(fill: .deepIndigo))
        }
        Button { swipe(.done, session) } label: { choice(.Cooking.done, "checkmark") }
            .buttonStyle(MainButtonStyle(fill: .coriander))
    }

    /// Without its picture at the largest sizes, so that both buttons fit side by side and the step keeps its room.
    @ViewBuilder private func choice(_ title: LocalizedStringResource, _ symbol: String) -> some View {
        if size.isAccessibilitySize { Text(title) } else { Label(title, systemImage: symbol) }
    }

    private func finished(_ session: CookingSession) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                Bunting()
                Sherito()
                Text(.Cooking.finished)
                    .font(.largeTitle.bold())
                    .fontDesign(.serif)
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(.Cooking.finishedText).foregroundStyle(.inkSoft)
                Button(.Cooking.finish) { finish(session) }.buttonStyle(MainButtonStyle())
            }
            .multilineTextAlignment(.center)
            .padding(20)
        }
    }

    private func swipe(_ swipe: Swipe, _ session: CookingSession) {
        didFail = !app.swipe(swipe, recipe, session, in: context)
        isOnCard = true
    }

    private func undo() {
        guard let session = sessions.first else { return }
        didFail = !app.undoSwipe(recipe, session, in: context)
        isOnCard = true
    }

    private func finish(_ session: CookingSession) {
        context.delete(session)
        didFail = !app.save(context)
        if !didFail { dismiss() }
    }
}

private struct StepCard: View {
    let recipe: Recipe
    let index: Int
    let deck: CookingDeck
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let step = recipe.steps[index]
        VStack(alignment: .leading, spacing: 0) {
            if !size.isAccessibilitySize { RecipeArt(look: recipe.look, tile: 74).frame(height: 128) }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !size.isAccessibilitySize { progress }
                    Text(step.text)
                        .font(.title.bold())
                        .fontDesign(.serif)
                        .foregroundStyle(.ink)
                    if let timer = step.timer {
                        VStack(alignment: .leading, spacing: 4) {
                            StepTimerLabel(timer: timer).font(.headline).foregroundStyle(.accent)
                            Text(.Cooking.timerStarts).font(.subheadline).foregroundStyle(.inkSoft)
                        }
                    }
                    if size.isAccessibilitySize { progress }
                    Text(deck.canPutOff ? .Cooking.swipeBoth : .Cooking.swipeDone)
                        .font(.footnote)
                        .foregroundStyle(.inkSoft)
                        .accessibilityHidden(true)
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// Below the step at the largest sizes, where the step needs the room at the top.
    private var progress: some View {
        Text(index < recipe.prep.count
            ? .Cooking.prepStep(done: deck.doneCount, total: deck.total)
            : .Cooking.cookStep(done: deck.doneCount, total: deck.total))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.inkSoft)
    }
}
