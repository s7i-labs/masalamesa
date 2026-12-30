import SwiftData
import SwiftUI

/// The steps of a recipe like the lines of a song: the current one in the middle, and its neighbours quieter.
struct StepList: View {
    let recipe: Recipe
    let batch: Batch
    let place: CookingPlace
    let timers: [KitchenTimer]
    /// The last one there is to see now. A swipe past it springs back.
    let last: Int
    /// The one in the middle, also while a finger still moves them. It's saved, and its timers start, once they rest.
    @Binding var shown: Int?
    let focus: AccessibilityFocusState<Int?>.Binding
    /// To write a note, once the dish is done.
    let write: () -> Void
    let onRest: (Int) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var scroll = StepScroll()
    @State private var phase = ScrollPhase.idle
    /// Only a finger moves them on. VoiceOver scrolls too, to read what's ahead, and that mustn't start a timer.
    @State private var isByHand = false
    /// The step that was lit up when the finger came down. A second swipe can come before the first is saved.
    @State private var start: Int?

    var body: some View {
        VStack(spacing: 0) {
            StepHeading(recipe: recipe, batch: batch, place: place, timers: timers)
            ScrollViewReader { reader in
                list
                    .onGeometryChange(for: Double.self) { $0.size.height } action: { scroll.height = $0 }
                    .onScrollGeometryChange(for: Double.self) { $0.contentOffset.y } action: { _, offset in
                        if phase == .interacting || phase == .decelerating {
                            shown = scroll.step(at: offset, among: 0 ... last)
                        }
                    }
                    .onScrollPhaseChange { _, phase, context in
                        self.phase = phase
                        if phase == .interacting {
                            isByHand = true
                            start = shown
                        }
                        if phase == .idle, isByHand {
                            isByHand = false
                            start = nil
                            rest(at: context.geometry.contentOffset.y, reader)
                        }
                    }
                    // The steps get their sizes in a few rounds, and other ones when the text or the room changes.
                    .onChange(of: scroll) { if phase == .idle { show(reader) } }
                    .onScrollGeometryChange(for: CGSize.self) { $0.contentSize } action: { _, _ in
                        if phase == .idle { show(reader) }
                    }
                    .onChange(of: place.current) {
                        guard shown != place.current else { return }
                        withAnimation(reducesMotion ? nil : .smooth(duration: 0.35)) { show(reader) }
                    }
            }
            .mask { edges }
            // Off the title, or iOS lets the steps pass under it.
            .padding(.top, 1)
        }
    }

    private nonisolated static let space = "steps"

    /// The steps fade in and out, instead of being cut through.
    private var edges: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 16)
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                ForEach(0 ... place.total, id: \.self) { index in
                    line(index)
                        .onGeometryChange(for: ClosedRange<Double>.self) {
                            let frame = $0.frame(in: .named(Self.space))
                            return frame.minY ... frame.maxY
                        } action: { scroll.steps[index] = $0 }
                }
            }
            // Without the room around them, which changes with the height, or iOS would be told of a mix of both.
            .coordinateSpace(.named(Self.space))
            // So that the first and the last can be there too.
            .padding(.top, scroll.height * StepScroll.middle)
            .padding(.bottom, scroll.height * (1 - StepScroll.middle))
            .padding(.horizontal, 22)
            .frame(maxWidth: 660)
            .frame(maxWidth: .infinity)
        }
        .scrollTargetBehavior(StepStops(scroll: scroll, current: start ?? place.current, last: last))
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("steps")
    }

    private func show(_ reader: ScrollViewProxy) {
        shown = place.current
        if let anchor = scroll.anchor(place.current) {
            reader.scrollTo(place.current, anchor: UnitPoint(x: 0, y: anchor))
        }
    }

    /// It has stopped, on another step or on the same one.
    private func rest(at offset: Double, _ reader: ScrollViewProxy) {
        guard let step = scroll.step(at: offset, among: 0 ... last), let rest = scroll.rest(step) else { return }
        shown = step
        if step != place.current { onRest(step) }
        // The room can change while it moves, such as when a timer starts.
        if step == place.current, offset < rest.lowerBound - 1 || offset > rest.upperBound + 1 { show(reader) }
    }

    private func line(_ index: Int) -> some View {
        let isCurrent = index == shown ?? place.current
        return Group {
            if index < place.total {
                StepLine(
                    step: recipe.steps[index].shown(in: app.units),
                    ingredients: recipe.ingredients(for: recipe.steps[index]).map { $0.scaled(batch, app.units) },
                    index: index, isCurrent: isCurrent, isDone: index < place.doneCount,
                    isRunning: timers.contains { $0.source == KitchenTimer.source(recipe.id, step: index) },
                    isAhead: place.isAhead && index >= place.doneCount, focus: focus
                )
            } else {
                // Not before it's time: it says that dinner is ready.
                ZStack {
                    if isCurrent {
                        FinishedLine(recipe: recipe, timers: timers, write: write, focus: focus, index: index)
                    }
                }
                // Its own room from the start, so that nothing moves when it comes.
                .frame(maxWidth: .infinity, minHeight: 360)
            }
        }
        // VoiceOver reads what shows. With the rest too, XCTest waited forever for the screen to come to rest.
        .accessibilityHidden(!scroll.shows(index, around: place.current))
        .animation(reducesMotion ? nil : .smooth(duration: 0.25), value: isCurrent)
    }
}

/// Stops with a step in its place.
private struct StepStops: ScrollTargetBehavior {
    let scroll: StepScroll
    let current: Int
    let last: Int

    func updateTarget(_ target: inout ScrollTarget, context _: TargetContext) {
        // iOS also asks when the app itself scrolls to a step, which has an anchor. Its place is right already, and
        // `scroll` can still be from before the text changed its size.
        guard target.anchor == nil,
              let stop = scroll.stop(near: target.rect.minY, from: current, last: last) else { return }
        target.rect.origin.y = stop
    }
}

/// Which step it is, and what it has to do with the timers that run. It stays in place above the steps.
private struct StepHeading: View {
    let recipe: Recipe
    let batch: Batch
    let place: CookingPlace
    let timers: [KitchenTimer]
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var size
    @State private var didFail = false

    var body: some View {
        if place.current < place.total {
            // Again whenever a timer ends, as the step may have waited for it.
            TimelineView(.explicit(KitchenTimer.moments(timers, from: app.world.now()))) { _ in
                VStack(alignment: .leading, spacing: 6) {
                    // The largest text has no room for both this and a button.
                    if !(size.isAccessibilitySize && (goneTimer != nil || !awaited.isEmpty)) {
                        Text(heading).font(.subheadline.weight(.semibold)).foregroundStyle(.inkSoft)
                    }
                    if !isShort { notes }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 8)
                .frame(maxWidth: 660, alignment: .leading)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .contain)
            }
            .saveFailedAlert($didFail)
        }
    }

    /// What the step has to do with a timer, and what they can do about it.
    @ViewBuilder private var notes: some View {
        let layout = size.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        if let timer = goneTimer {
            layout {
                line(Text(timer.label), "timer")
                Button(.Cooking.startAgain) {
                    didFail = !app.startAgain(place.current, recipe, in: context)
                }
                .buttonStyle(QuietButtonStyle())
                .fixedSize()
                .accessibilityLabel(.Cooking.startAgainSpoken(name: timer.name))
            }
        } else if let note {
            layout {
                line(Text(note.0), note.1)
                if awaited.count > 1 {
                    // The sauce can be done before the macaroni.
                    Menu(.Cooking.doneEarly) {
                        ForEach(awaited) { timer in
                            Button(timer.name) { didFail = !app.stop(timer, in: context) }
                        }
                    }
                    .buttonStyle(QuietButtonStyle())
                    .fixedSize()
                } else if let timer = awaited.first {
                    Button(.Cooking.doneEarly) { didFail = !app.stop(timer, in: context) }
                        .buttonStyle(QuietButtonStyle())
                        .fixedSize()
                        .accessibilityLabel(.Cooking.doneEarlySpoken(names: timer.name))
                }
            }
        }
    }

    private func line(_ text: Text, _ symbol: String) -> some View {
        Label { text } icon: { Image(systemName: symbol) }
            .font(.headline)
            .foregroundStyle(.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Of a step they've been past and look at again, if it no longer runs. It may have started by a stray swipe, or
    /// the dish needs longer.
    private var goneTimer: Recipe.StepTimer? {
        guard !place.isAhead, place.current < place.doneCount else { return nil }
        let source = KitchenTimer.source(recipe.id, step: place.current)
        return timers.contains { $0.source == source } ? nil : recipe.steps[place.current].timer
    }

    /// The timers this step waits for, if it's the one they're on.
    private var awaited: [KitchenTimer] {
        guard !place.isAhead else { return [] }
        let sources = Set(recipe.needs(at: place.current).map { KitchenTimer.source(recipe.id, step: $0) })
        return timers.filter { sources.contains($0.source) && $0.end > app.world.now() }
    }

    /// The largest text needs the room for the step.
    private var isShort: Bool {
        place.isAhead && size.isAccessibilitySize
    }

    /// Such as "Cook · 7 of 8 · 2×", as nothing else says that the amounts aren't the recipe's own.
    private var heading: String {
        let batch = batch == .whole ? [] : [batch.label]
        return ([String(localized: progress)] + batch).joined(separator: " · ")
    }

    private var progress: LocalizedStringResource {
        if isShort { return .Cooking.ahead }
        if size.isAccessibilitySize { return .Cooking.stepOf(number: place.current + 1, total: place.total) }
        return place.current < recipe.prep.count
            ? .Cooking.prepStep(number: place.current + 1, total: place.total)
            : .Cooking.cookStep(number: place.current + 1, total: place.total)
    }

    private var note: (LocalizedStringResource, String)? {
        if place.isAhead { return (.Cooking.lookingAhead(number: place.doneCount + 1), "eye") }
        let now = app.world.now()
        switch recipe.waiting(at: place.current, running: Set(recipe.ends(timers, after: now).keys)) {
        case let .until(names): return (.Cooking.waitFor(names: names.formatted()), "hourglass")
        // At the largest text the step needs the room, and the timers show below it anyway.
        case .meanwhile where size.isAccessibilitySize: return nil
        case let .meanwhile(names): return (.Cooking.meanwhile(names: names.formatted()), "hourglass")
        case nil: return nil
        }
    }
}

/// One step, with all it needs. It takes the same room whether it's current or not, or the others would jump.
private struct StepLine: View {
    let step: Recipe.Step
    let ingredients: [Recipe.Ingredient]
    let index: Int
    let isCurrent: Bool
    /// They've been past it, so its timer has started.
    let isDone: Bool
    let isRunning: Bool
    /// They only read it, so its timer doesn't start.
    let isAhead: Bool
    let focus: AccessibilityFocusState<Int?>.Binding
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                Text(Units.fractions(step.text))
                    // Large, to be read from across the counter.
                    .font(size.isAccessibilitySize ? .title.bold() : .largeTitle.bold())
                    .fontDesign(.serif)
                if !ingredients.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(ingredients, id: \.name) { IngredientLine(ingredient: $0, isQuiet: !isCurrent) }
                    }
                    .font(.title3)
                }
                if let timer = step.timer {
                    VStack(alignment: .leading, spacing: 4) {
                        StepTimerLabel(timer: timer).font(.headline)
                        // It keeps its room, or the steps would jump when a timer is cancelled.
                        Text(starts).font(.subheadline.weight(.medium)).opacity(isOver ? 0 : 1)
                    }
                }
                if let reminder = step.reminder { Label(reminder, systemImage: "lightbulb").font(.headline) }
                if index == 0 { Text(.Cooking.swipe).font(.footnote).opacity(isCurrent ? 1 : 0) }
            }
            .foregroundStyle(isCurrent ? Color.ink : .inkSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(spoken))
            .accessibilityIdentifier("step")
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
            .accessibilityFocused(focus, equals: index)
            if let ready = step.ready { ReadyButton(ready: ready) }
        }
        .scaleEffect(isCurrent || size.isAccessibilitySize || reducesMotion ? 1 : 0.86, anchor: .leading)
    }

    /// It started, and has ended or was cancelled since.
    private var isOver: Bool {
        isDone && !isRunning
    }

    private var starts: LocalizedStringResource {
        isDone ? .Cooking.timerStarted : isAhead ? .Cooking.timerWaits : .Cooking.timerStarts
    }

    /// The whole step in one go.
    private var spoken: String {
        let timer = step.timer.map { [$0.label] + (isOver ? [] : [String(localized: starts)]) } ?? []
        let amounts = ingredients.map { "\($0.amount) \($0.name)" }
        let look = isCurrent && isAhead ? [String(localized: .Cooking.ahead)] : []
        return (look + [step.text] + amounts + timer + [step.reminder].compactMap(\.self)).joined(separator: "\n")
    }
}
