import AlarmKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct TimerWidgets: WidgetBundle {
    var body: some Widget {
        TimerActivity()
    }
}

/// A timer that runs, on the Lock Screen and in the Dynamic Island. iOS starts and ends it with the alarm.
struct TimerActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<TimerAlarm>.self) { context in
            TimerCard(name: context.attributes.metadata?.name ?? "", state: context.state)
        } dynamicIsland: { context in
            let name = context.attributes.metadata?.name
            let tint = context.attributes.tintColor
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: name ?? "")
                            .font(.title3.bold())
                            .fontDesign(.serif)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        DoneAt(mode: context.state.mode).foregroundStyle(.secondary)
                    }
                    .padding(.leading, 8)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    TimeLeft(mode: context.state.mode)
                        .font(.title.bold())
                        .foregroundStyle(tint)
                        .padding(.trailing, 8)
                        .frame(maxHeight: .infinity)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        Progress(mode: context.state.mode, tint: tint)
                        TimerActions(name: name ?? "", alarm: context.state.alarmID, fill: .white.opacity(0.16))
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(tint).accessibilityLabel(Text(verbatim: name ?? ""))
            } compactTrailing: {
                // The Island gives a countdown all the room there is, unless it's told how much it needs.
                TimeLeft(mode: context.state.mode).foregroundStyle(tint).frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(tint).accessibilityLabel(Text(verbatim: name ?? ""))
            }
            .keylineTint(tint)
        }
    }
}

/// On the Lock Screen: the app's paper, ink and chile.
private struct TimerCard: View {
    let name: String
    let state: AlarmPresentationState
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let mode = state.mode
        // iOS cuts off what's higher than 160 points, so the largest text does without the bar.
        VStack(spacing: 10) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: name)
                        .font(.title2.bold())
                        .fontDesign(.serif)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    DoneAt(mode: mode).foregroundStyle(color(Palette.inkSoft))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                TimeLeft(mode: mode)
                    .font(.system(size: 44, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            if !size.isAccessibilitySize { Progress(mode: mode, tint: color(Palette.accent)) }
            TimerActions(name: name, alarm: state.alarmID, fill: color(Palette.hairline))
        }
        .foregroundStyle(color(Palette.ink))
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        // iOS drops the tint when the text size changes, and the words would be on the timer's yellow.
        .background(color(Palette.paper))
        .activityBackgroundTint(color(Palette.paper))
        .activitySystemActionForegroundColor(color(Palette.ink))
    }

    /// A plain one. iOS draws this outside the app, and shows nothing for a colour that picks light or
    /// dark itself.
    private func color(_ pair: ColorPair) -> Color {
        let hex = scheme == .dark ? pair.dark : pair.light
        let part = { (shift: UInt32) in Double((hex >> shift) & 0xFF) / 255 }
        return Color(red: part(16), green: part(8), blue: part(0))
    }
}

/// The same two as in the app, without unlocking or opening it.
private struct TimerActions: View {
    let name: String
    let alarm: UUID
    let fill: Color

    var body: some View {
        HStack(spacing: 10) {
            Button(intent: AddMinuteIntent(alarm: alarm)) { label(.Timers.addMinute) }
                .accessibilityLabel(.Timers.addMinuteTo(name: name))
            Button(intent: CancelTimerIntent(alarm: alarm)) { label(.Timers.cancel) }
                .accessibilityLabel(.Timers.cancelNamed(name: name))
        }
        .buttonStyle(.plain)
    }

    private func label(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
            .background(fill, in: .rect(cornerRadius: 12))
            .contentShape(.rect)
    }
}

/// The time of day it's done, for a glance from across the kitchen.
private struct DoneAt: View {
    let mode: AlarmPresentationState.Mode

    var body: some View {
        if case let .countdown(countdown) = mode {
            HStack(spacing: 4) {
                Image(systemName: "bell.fill").imageScale(.small).accessibilityHidden(true)
                Text(countdown.fireDate, style: .time)
            }
            .font(.subheadline)
        }
    }
}

/// Fills up by itself, without the app.
private struct Progress: View {
    let mode: AlarmPresentationState.Mode
    let tint: Color

    var body: some View {
        if case let .countdown(countdown) = mode {
            let start = countdown.fireDate.addingTimeInterval(-max(1, countdown.totalCountdownDuration))
            ProgressView(timerInterval: start ... countdown.fireDate, countsDown: false) {} currentValueLabel: {}
                .tint(tint)
                // The time beside it says the same.
                .accessibilityHidden(true)
        }
    }
}

/// Counts down by itself, without the app.
private struct TimeLeft: View {
    let mode: AlarmPresentationState.Mode

    var body: some View {
        switch mode {
        case let .countdown(countdown):
            Text(timerInterval: min(countdown.startDate, countdown.fireDate) ... countdown.fireDate)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        default:
            Image(systemName: "bell.fill")
        }
    }
}
