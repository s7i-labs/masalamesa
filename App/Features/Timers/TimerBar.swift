import SwiftData
import SwiftUI

extension View {
    /// The timers that run, at the bottom of a screen.
    func timerBar(isShown: Bool = true) -> some View {
        modifier(TimerBarBelow(isShown: isShown))
    }
}

/// Holds the sheet too. The bar goes with the last timer and when an iPhone turns, and would take the sheet with it.
private struct TimerBarBelow: ViewModifier {
    let isShown: Bool
    @State private var showsAll = false

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) { if isShown { TimerBar { showsAll = true } } }
            .sheet(isPresented: $showsAll) { TimersSheet() }
    }
}

/// The timer that needs someone soonest, wherever they are in the app. One that's done doesn't hide the next one.
/// Nothing if there are none.
struct TimerBar: View {
    /// Shows all of them.
    let open: () -> Void
    @Environment(AppModel.self) private var app
    @Environment(AlarmKeeper.self) private var keeper
    @Query(sort: \KitchenTimer.end) private var timers: [KitchenTimer]
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.modelContext) private var context
    @State private var didFail = false

    var body: some View {
        if let first = timers.first {
            // Again when one ends.
            TimelineView(.explicit(KitchenTimer.moments(timers, from: app.world.now()))) { _ in bar(first) }
                .saveFailedAlert($didFail)
        }
    }

    /// The next one that runs, or else another that's done.
    private func second(after first: KitchenTimer) -> KitchenTimer? {
        let now = app.world.now()
        guard first.end <= now else { return nil }
        return timers.first { $0.end > now } ?? timers.dropFirst().first
    }

    private func bar(_ first: KitchenTimer) -> some View {
        let second = second(after: first)
        return VStack(alignment: .leading, spacing: 8) {
            if size.isAccessibilitySize {
                if first.end <= app.world.now() {
                    // It rings, so what stops it can't be a tap away.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            shortWords(first)
                            Spacer(minLength: 0)
                            stop(first)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            shortWords(first)
                            stop(first)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    shortWords(first)
                }
            } else {
                // One row on an iPhone held sideways, where height is scarce.
                let layout = height == .compact
                    ? AnyLayout(HStackLayout(spacing: 10))
                    : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                layout {
                    TimerRow(timer: first)
                    let more = timers.count - (second == nil ? 1 : 2)
                    if second != nil || more > 0 {
                        HStack(spacing: 10) {
                            if let second { TimerLine(timer: second, open: open) }
                            if more > 0 {
                                Button(.Timers.more(count: more), action: open).buttonStyle(QuietButtonStyle())
                                    .fixedSize()
                            }
                        }
                    }
                    if !keeper.canRing { CannotRing(open: open) }
                }
            }
        }
        .padding(height == .compact ? 8 : 14)
        .frame(maxWidth: 660)
        .background(.paperRaised, in: .rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.hairline) }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        // Down to the screen's edge, or half-covered text shows between this and the tab bar.
        .background(.paper)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pinned-bar")
    }

    /// Short, or the bar would cover the recipe. The rest is a tap away.
    private func shortWords(_ first: KitchenTimer) -> some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 12) {
                    TimerWords(timer: first, isShort: true)
                    if !keeper.canRing { Image(systemName: "bell.slash").accessibilityLabel(.Timers.onlyOpen) }
                }
                // Not while it rings: Stop needs the room.
                if timers.count > 1, first.end > app.world.now() {
                    Text(.Timers.more(count: timers.count - 1)).font(.footnote)
                }
            }
            .foregroundStyle(.ink)
            .frame(maxWidth: first.end > app.world.now() ? .infinity : nil, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    private func stop(_ timer: KitchenTimer) -> some View {
        Button(.Timers.stop) { didFail = !app.stop(timer, in: context) }
            .buttonStyle(QuietButtonStyle())
            .fixedSize()
            .accessibilityLabel(.Timers.stopNamed(name: timer.fullName(among: timers)))
            .accessibilityInputLabels([Text(.Timers.stop), Text(.Timers.stopNamed(name: timer.name))])
    }
}

/// A second timer in one line, so that the bar leaves room for the recipe.
private struct TimerLine: View {
    let timer: KitchenTimer
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            TimerWords(timer: timer, isLine: true).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
        .buttonStyle(.plain)
    }
}

/// Said where a timer runs, as someone may have answered iOS's question with their hands full.
private struct CannotRing: View {
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            Label(.Timers.onlyOpen, systemImage: "bell.slash")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.ink)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// All the timers, beside what someone is doing, where there's room for both.
struct TimerColumn: View {
    /// Shows all of them, with a way to start one.
    let open: () -> Void

    var body: some View {
        ScrollView { TimerStack(open: open).padding(16) }
            .scrollBounceBehavior(.basedOnSize)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("timer-column")
    }
}

struct TimerStack: View {
    let open: () -> Void
    @Environment(AlarmKeeper.self) private var keeper
    @Query(sort: \KitchenTimer.end) private var timers: [KitchenTimer]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(.Timers.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.inkSoft)
                .accessibilityAddTraits(.isHeader)
            ForEach(timers) { timer in
                TimerRow(timer: timer, isLarge: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.paperRaised, in: .rect(cornerRadius: 16))
                    .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.hairline) }
            }
            if !keeper.canRing { CannotRing(open: open) }
        }
    }
}

/// One timer, with what can be done to it.
struct TimerRow: View {
    let timer: KitchenTimer
    var isLarge = false
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var timers: [KitchenTimer]
    @State private var didFail = false

    var body: some View {
        TimelineView(.periodic(from: app.world.now(), by: 1)) { _ in
            let countdown = Countdown(end: timer.end, now: app.world.now())
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    TimerWords(timer: timer, isLarge: isLarge)
                    Spacer(minLength: 0)
                    buttons(countdown)
                }
                VStack(alignment: .leading, spacing: 10) {
                    TimerWords(timer: timer, isLarge: isLarge)
                    HStack(spacing: 10) { buttons(countdown) }
                }
                VStack(alignment: .leading, spacing: 10) {
                    TimerWords(timer: timer, isLarge: isLarge)
                    buttons(countdown)
                }
            }
        }
        .saveFailedAlert($didFail)
    }

    @ViewBuilder private func buttons(_ countdown: Countdown) -> some View {
        let name = timer.fullName(among: timers)
        Button(.Timers.addMinute) { didFail = !app.addMinute(to: timer, in: context) }
            .buttonStyle(QuietButtonStyle())
            .fixedSize()
            .accessibilityLabel(.Timers.addMinuteTo(name: name))
            // Voice Control goes by what people see.
            .accessibilityInputLabels([Text(.Timers.addMinute), Text(.Timers.addMinuteTo(name: name))])
        let stop = LocalizedStringResource.Timers.stopNamed(name: name)
        let cancel = LocalizedStringResource.Timers.cancelNamed(name: name)
        Button(countdown.isDone ? .Timers.stop : .Timers.cancel) { didFail = !app.stop(timer, in: context) }
            .buttonStyle(QuietButtonStyle())
            .fixedSize()
            .accessibilityLabel(countdown.isDone ? stop : cancel)
            .accessibilityInputLabels(
                countdown.isDone ? [Text(.Timers.stop), Text(stop)] : [Text(.Timers.cancel), Text(cancel)]
            )
    }
}

/// A timer's name and how long it has left.
struct TimerWords: View {
    let timer: KitchenTimer
    /// To be read from across the kitchen, where there's room.
    var isLarge = false
    var isLine = false
    /// Without the dish, for the largest text in the bar. VoiceOver still says it, and it's a tap away.
    var isShort = false
    @Environment(AppModel.self) private var app
    @Query private var timers: [KitchenTimer]
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        TimelineView(.periodic(from: app.world.now(), by: 1)) { _ in
            let countdown = Countdown(end: timer.end, now: app.world.now())
            let layout = isLine
                ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            layout {
                VStack(alignment: .leading, spacing: 0) {
                    Text(timer.name).font(.subheadline.weight(.semibold)).foregroundStyle(.ink)
                    if let dish = timer.dish(among: timers), !isShort {
                        // It wraps, instead of pushing the buttons to a row of their own.
                        Text(dish)
                            .font(.footnote)
                            .foregroundStyle(.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(idealWidth: size.isAccessibilitySize ? nil : 110, alignment: .leading)
                    }
                }
                if countdown.isDone {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.fill")
                        Text(words(countdown))
                    }
                    .font(isLine ? .headline : .title2.bold())
                    .foregroundStyle(.danger)
                } else {
                    Text(countdown.clock)
                        .font((isLarge ? Font.largeTitle : isLine ? .headline : .title).bold().monospacedDigit())
                        .foregroundStyle(.ink)
                }
            }
            .contentShape(.rect)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(name))
            .accessibilityValue(countdown.isDone
                ? Text(.Timers.doneAgo(time: Countdown.words(countdown.over)))
                : Text(.Timers.left(time: Countdown.words(countdown.left))))
            .accessibilityAddTraits(.updatesFrequently)
        }
    }

    private var name: String {
        timer.fullName(among: timers)
    }

    private func words(_ countdown: Countdown) -> LocalizedStringResource {
        if timer.isReminder { return .Timers.now }
        // How long the pan has waited matters, but not to the second.
        guard countdown.over >= 60 else { return .Timers.done }
        let time = Duration.seconds(countdown.over / 60 * 60)
        return .Timers.doneFor(time: time.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
    }
}
