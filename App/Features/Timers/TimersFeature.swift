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

    func start(_ app: AppModel) {
        #if !targetEnvironment(macCatalyst)
            TimerButtons.addMinute = { await app.addMinute(toAlarm: $0, .main) }
            TimerButtons.cancel = { await app.cancel(alarm: $0, .main) }
        #endif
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

    /// From the Lock Screen, where nobody would see that it went wrong. So the new alarm is set before the old one
    /// goes: if iOS refuses, everything stays as it was, and it still rings.
    func addMinute(toAlarm id: UUID, _ keeper: AlarmKeeper) async {
        guard let context = store?.mainContext else { return }
        guard let timer = timer(id, in: context) else { return await startOver(id, in: context, keeper) }
        let hasEnded = timer.end <= world.now()
        let (new, end) = (UUID(), Countdown.addingMinute(to: timer.end, now: world.now()))
        do {
            let name = try timer.fullName(among: context.fetch(FetchDescriptor<KitchenTimer>()))
            try await world.alarms.set(new, name: name, end: end, countsDown: !timer.isReminder)
        } catch {
            world.record(.failed(.setAlarm, error))
            // One that has ended won't ring again, so then the app itself counts the minute.
            if !hasEnded { return }
        }
        // It may have been stopped or changed in the app meanwhile. Then the new alarm goes again.
        if let timer = self.timer(id, in: context) {
            timer.end = end
            timer.alarmID = new
            _ = save(context)
        }
        await keeper.match(self)
    }

    /// From the Lock Screen too.
    func cancel(alarm id: UUID, _ keeper: AlarmKeeper) async {
        guard let context = store?.mainContext, let timer = timer(id, in: context) else { return }
        if timer.end <= world.now() { keeper.lastStopped = .init(alarm: id, name: timer.name, source: timer.source) }
        _ = stop(timer, in: context)
        await keeper.match(self)
    }

    /// iOS stopped it first, though they asked for a minute.
    private func startOver(_ id: UUID, in context: ModelContext, _ keeper: AlarmKeeper) async {
        guard let old = keeper.lastStopped, old.alarm == id else { return }
        keeper.lastStopped = nil
        context.insert(KitchenTimer(name: old.name, end: world.now().addingTimeInterval(60), source: old.source))
        _ = save(context)
        await keeper.match(self)
    }

    private func timer(_ alarm: UUID, in context: ModelContext) -> KitchenTimer? {
        do {
            return try context.fetch(FetchDescriptor<KitchenTimer>(predicate: #Predicate { $0.alarmID == alarm })).first
        } catch {
            world.record(.failed(.save, error))
            return nil
        }
    }

    /// With the reminders that belong to it.
    func stop(_ timer: KitchenTimer, in context: ModelContext) -> Bool {
        if !timer.source.isEmpty, !timer.isReminder {
            let reminder = timer.source + "!"
            do {
                try context.fetch(FetchDescriptor<KitchenTimer>(predicate: #Predicate { $0.source == reminder }))
                    .forEach(context.delete)
            } catch {
                world.record(.failed(.save, error))
                return false
            }
        }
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
