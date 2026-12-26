import SwiftData
import SwiftUI

extension View {
    /// The timers that run, at the bottom of a screen.
    func timerBar() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { TimerBar() }
    }
}

/// The timer that needs someone soonest, wherever they are in the app. Nothing if none runs.
struct TimerBar: View {
    @Query(sort: \KitchenTimer.end) private var timers: [KitchenTimer]
    @State private var showsAll = false
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        if let first = timers.first {
            VStack(alignment: .leading, spacing: 8) {
                if size.isAccessibilitySize {
                    // One line, or the bar would cover the recipe. Its buttons are a tap away.
                    Button { showsAll = true } label: { TimerWords(timer: first) }.buttonStyle(.plain)
                } else {
                    // One row on an iPhone held sideways, where height is scarce.
                    let layout = height == .compact
                        ? AnyLayout(HStackLayout(spacing: 10))
                        : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                    layout {
                        TimerRow(timer: first)
                        if timers.count > 1 {
                            Button(.Timers.more(count: timers.count - 1)) { showsAll = true }
                                .buttonStyle(QuietButtonStyle())
                        }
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
            .accessibilityIdentifier("bottom-bar")
            .sheet(isPresented: $showsAll) { TimersSheet() }
        }
    }
}

/// One timer, with what can be done to it.
struct TimerRow: View {
    let timer: KitchenTimer
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @State private var didFail = false

    var body: some View {
        TimelineView(.periodic(from: app.world.now(), by: 1)) { _ in
            let countdown = Countdown(end: timer.end, now: app.world.now())
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    TimerWords(timer: timer)
                    Spacer(minLength: 0)
                    buttons(countdown)
                }
                VStack(alignment: .leading, spacing: 10) {
                    TimerWords(timer: timer)
                    HStack(spacing: 10) { buttons(countdown) }
                }
                VStack(alignment: .leading, spacing: 10) {
                    TimerWords(timer: timer)
                    buttons(countdown)
                }
            }
        }
        .saveFailedAlert($didFail)
    }

    @ViewBuilder private func buttons(_ countdown: Countdown) -> some View {
        Button(.Timers.addMinute) { didFail = !app.addMinute(to: timer, in: context) }
            .buttonStyle(QuietButtonStyle())
            .accessibilityLabel(.Timers.addMinuteTo(name: timer.name))
        let stop = LocalizedStringResource.Timers.stopNamed(name: timer.name)
        let cancel = LocalizedStringResource.Timers.cancelNamed(name: timer.name)
        Button(countdown.isDone ? .Timers.stop : .Timers.cancel) { didFail = !app.stop(timer, in: context) }
            .buttonStyle(QuietButtonStyle())
            .accessibilityLabel(countdown.isDone ? stop : cancel)
    }
}

/// A timer's name and how long it has left.
struct TimerWords: View {
    let timer: KitchenTimer
    @Environment(AppModel.self) private var app

    var body: some View {
        TimelineView(.periodic(from: app.world.now(), by: 1)) { _ in
            let countdown = Countdown(end: timer.end, now: app.world.now())
            VStack(alignment: .leading, spacing: 0) {
                Text(timer.name).font(.subheadline.weight(.semibold)).foregroundStyle(.ink)
                if countdown.isDone {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.fill")
                        Text(.Timers.done)
                    }
                    .font(.title2.bold())
                    .foregroundStyle(.danger)
                } else {
                    Text(countdown.clock).font(.title2.bold().monospacedDigit()).foregroundStyle(.ink)
                }
            }
            .contentShape(.rect)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(timer.name))
            .accessibilityValue(countdown.isDone
                ? Text(.Timers.doneAgo(time: Countdown.words(countdown.over)))
                : Text(.Timers.left(time: Countdown.words(countdown.left))))
            .accessibilityAddTraits(.updatesFrequently)
        }
    }
}
