import SwiftData
import SwiftUI

/// Dinner is ready once its last timer is done, and not while it's still in the oven.
struct FinishedLine: View {
    let recipe: Recipe
    let timers: [KitchenTimer]
    let write: () -> Void
    let focus: AccessibilityFocusState<Int?>.Binding
    let index: Int
    @Environment(AppModel.self) private var app
    @Query private var cooked: [CookedRecipe]

    init(
        recipe: Recipe, timers: [KitchenTimer], write: @escaping () -> Void,
        focus: AccessibilityFocusState<Int?>.Binding, index: Int
    ) {
        self.recipe = recipe
        self.timers = timers
        self.write = write
        self.focus = focus
        self.index = index
        let id = recipe.id
        _cooked = Query(filter: #Predicate { $0.recipeID == id })
    }

    var body: some View {
        TimelineView(.explicit(KitchenTimer.moments(timers, from: app.world.now()))) { _ in
            let last = recipe.lastTimer(timers, after: app.world.now())
            VStack(spacing: 18) {
                if last == nil { Sherito() }
                Text(last == nil ? .Cooking.finished : .Cooking.almost)
                    .font(.largeTitle.bold())
                    .fontDesign(.serif)
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused(focus, equals: index)
                Text(last.map { .Cooking.almostText(name: $0.name) } ?? words)
                    .foregroundStyle(.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                NoteView(recipe: recipe, place: .finished, write: write)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            // It changes by itself, while they may be at the oven.
            .onChange(of: last == nil) { _, isReady in
                if isReady { app.world.announce(String(localized: .Cooking.finished)) }
            }
            // It wasn't there yet when they tapped Next, so VoiceOver couldn't go to it.
            .onAppear { focus.wrappedValue = index }
        }
    }

    /// This time counts too, though it's saved only when they finish.
    private var words: LocalizedStringResource {
        let times = (cooked.first?.times ?? 0) + 1
        return times == 1 ? .Cooking.finishedText : .Cooking.timesNow(count: times)
    }
}
