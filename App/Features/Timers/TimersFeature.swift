import SwiftData
import SwiftUI

/// Kitchen timers. The saved ones are the truth, and `AlarmKeeper` makes iOS's alarms match them.
struct TimersFeature: FeatureParts {
    nonisolated var saved: [SavedKind] {
        [SavedKind(KitchenTimer.self, title: .Timers.title, sort: [SortDescriptor(\.end)]) {
            "\($0.name): \($0.end.formatted(date: .abbreviated, time: .shortened))"
        }]
    }

    var tab: FeatureTab? {
        FeatureTab(title: .Timers.title, symbol: "timer", view: AnyView(NavigationStack { TimersView() }))
    }

    func wrap(_ content: AnyView, _ app: AppModel) -> AnyView {
        AnyView(AlarmsWrap(content: content, app: app))
    }
}

extension AppModel {
    /// False if it couldn't be saved. The alarm follows by itself.
    func startTimer(_ name: String, minutes: Int, in context: ModelContext) -> Bool {
        context.insert(KitchenTimer(name: name, end: world.now().addingTimeInterval(Double(minutes) * 60)))
        guard save(context) else { return false }
        world.record(.timerStarted(minutes: minutes))
        return true
    }

    func addMinute(to timer: KitchenTimer, in context: ModelContext) -> Bool {
        timer.end = Countdown.addingMinute(to: timer.end, now: world.now())
        timer.alarmID = UUID()
        return save(context)
    }

    func stop(_ timer: KitchenTimer, in context: ModelContext) -> Bool {
        context.delete(timer)
        return save(context)
    }

    /// Puts away the ones that were done more than an hour ago, so that last night's aren't there in the morning.
    func removeOldTimers(in context: ModelContext) {
        let hourAgo = world.now().addingTimeInterval(-3600)
        do {
            let old = try context.fetch(FetchDescriptor<KitchenTimer>(predicate: #Predicate { $0.end < hourAgo }))
            guard !old.isEmpty else { return }
            old.forEach(context.delete)
            _ = save(context)
        } catch {
            world.record(.failed(.save, error))
        }
    }
}
