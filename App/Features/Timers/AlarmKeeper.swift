import Foundation
import Observation
import SwiftData
import SwiftUI

/// Makes iOS's alarms the same as the timers that are saved, whatever changed them.
@Observable
final class AlarmKeeper {
    /// False if iOS won't ring for the timers. Then the app makes a sound itself, while it's open.
    private(set) var canRing = true
    /// The screen stays on while someone cooks: their hands are full.
    var isCooking = false
    @ObservationIgnored private var isMatching = false
    @ObservationIgnored private var changedMeanwhile = false

    /// One at a time. If the timers change while iOS is being told, it goes round again.
    func match(_ app: AppModel) async {
        changedMeanwhile = true
        guard !isMatching else { return }
        isMatching = true
        while changedMeanwhile {
            changedMeanwhile = false
            await matchOnce(app)
        }
        isMatching = false
    }

    private func matchOnce(_ app: AppModel) async {
        guard let context = app.store?.mainContext else { return }
        let alarms = app.world.alarms
        do {
            let now = app.world.now()
            let runs = try context.fetch(FetchDescriptor<KitchenTimer>()).contains { $0.end > now }
            // Only once there's a timer to ring for.
            if runs, alarms.permission == .notAsked {
                do { _ = try await alarms.ask() } catch { app.world.record(.failed(.askForAlarms, error)) }
            }
            canRing = alarms.permission != .refused
            guard alarms.permission == .allowed else {
                if runs { canRing = false }
                return
            }
            // Read after the wait, or a timer that was stopped meanwhile would ring.
            let timers = try context.fetch(FetchDescriptor<KitchenTimer>())
            let wanted = timers.map { AlarmChanges.Wanted(id: $0.alarmID, end: $0.end) }
            let changes = try AlarmChanges(timers: wanted, alarms: alarms.all(), now: app.world.now())
            remove(changes.remove, app)
            for timer in timers where changes.add.contains(timer.alarmID) && !timer.isDeleted {
                await add(timer.alarmID, name: timer.name, end: timer.end, app)
            }
            if !changes.add.isEmpty || !changes.remove.isEmpty {
                app.world.record(.alarmsChanged(added: changes.add.count, removed: changes.remove.count))
            }
        } catch {
            canRing = false
            app.world.record(.failed(.setAlarm, error))
        }
    }

    private func add(_ id: UUID, name: String, end: Date, _ app: AppModel) async {
        do {
            try await app.world.alarms.set(id, name: name, end: end)
        } catch {
            canRing = false
            app.world.record(.failed(.setAlarm, error))
        }
    }

    private func remove(_ ids: Set<UUID>, _ app: AppModel) {
        for id in ids {
            do { try app.world.alarms.remove(id) } catch { app.world.record(.failed(.removeAlarm, error)) }
        }
    }
}

/// Around every screen, so that alarms follow the timers wherever someone changes them.
struct AlarmsWrap: View {
    let content: AnyView
    let app: AppModel
    @State private var keeper = AlarmKeeper()

    var body: some View {
        content
            .environment(keeper)
            .background {
                if let store = app.store { AlarmsWatcher(app: app, keeper: keeper).modelContainer(store) }
            }
    }
}

private struct AlarmsWatcher: View {
    let app: AppModel
    let keeper: AlarmKeeper
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @Query(sort: \KitchenTimer.end) private var timers: [KitchenTimer]

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .task(id: timers.map(\.alarmID)) { await keeper.match(app) }
            .task(id: soundsNeeded) { await sound() }
            .onChange(of: scenePhase, initial: true) {
                guard scenePhase == .active else { return }
                app.removeOldTimers(in: context)
                // They may have changed the permission in Settings.
                Task { await keeper.match(app) }
            }
            .onChange(of: staysAwake, initial: true) { app.world.keepAwake(staysAwake) }
    }

    /// Also for a timer that only the app itself can sound.
    private var staysAwake: Bool {
        keeper.isCooking || (!keeper.canRing && !timers.isEmpty)
    }

    private var soundsNeeded: [Date] {
        keeper.canRing || scenePhase != .active ? [] : timers.map(\.end)
    }

    /// Waits for the next timer that ends, then makes a sound every two seconds for a minute, or until it's stopped.
    private func sound() async {
        for end in soundsNeeded {
            let wait = end.timeIntervalSince(app.world.now())
            guard wait > 0 else { continue }
            do {
                try await Task.sleep(for: .seconds(wait))
                for _ in 0 ..< 30 {
                    app.world.chime()
                    try await Task.sleep(for: .seconds(2))
                }
            } catch {
                return // The timers changed, and this starts again for the new ones.
            }
        }
    }
}
