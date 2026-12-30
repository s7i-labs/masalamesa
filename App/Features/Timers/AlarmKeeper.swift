import Foundation
import Observation
import SwiftData
import SwiftUI

/// Makes iOS's alarms the same as the timers that are saved, whatever changed them.
@Observable
final class AlarmKeeper {
    /// The app's one, also for the buttons on the Lock Screen. Two would tell iOS the same thing at once.
    static let main = AlarmKeeper()

    /// False if iOS won't ring for the timers. Then the app makes a sound itself, while it's open.
    private(set) var canRing = true
    /// While iOS's question is on the screen, nothing but the app would ring.
    private(set) var isAsking = false
    /// The screen stays on while someone cooks: their hands are full.
    var isCooking = false
    /// Goes up each time Siri takes the cooking a step on.
    var voiceMoves = 0
    /// The recipe they read ahead in, if they do. Siri can't see the screen.
    @ObservationIgnored var readsAhead: String?
    /// The last one that had ended when it was stopped outside the app. Its alarm also offers one more minute, and iOS
    /// doesn't say whether it runs both for one tap.
    @ObservationIgnored var lastStopped: Stopped?
    @ObservationIgnored private var isMatching = false
    @ObservationIgnored private var changedMeanwhile = false

    struct Stopped {
        let alarm: UUID
        let name: String
        let source: String
    }

    /// One at a time. If the timers change while iOS is being told, it goes round again.
    /// - Parameter asks: whether iOS may put its question about alarms on the screen.
    func match(_ app: AppModel, asks: Bool = true) async {
        changedMeanwhile = true
        guard !isMatching else { return }
        isMatching = true
        while changedMeanwhile {
            changedMeanwhile = false
            await matchOnce(app, asks: asks)
        }
        isMatching = false
    }

    private func matchOnce(_ app: AppModel, asks: Bool) async {
        guard let context = app.store?.mainContext else { return }
        let alarms = app.world.alarms
        do {
            let now = app.world.now()
            let runs = try context.fetch(FetchDescriptor<KitchenTimer>()).contains { $0.end > now }
            // Only once there's a timer to ring for.
            if runs, asks, alarms.permission == .notAsked {
                isAsking = true
                defer { isAsking = false }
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
                await add(timer, name: timer.fullName(among: timers), app)
            }
            if !changes.add.isEmpty || !changes.remove.isEmpty {
                app.world.record(.alarmsChanged(added: changes.add.count, removed: changes.remove.count))
            }
        } catch {
            canRing = false
            app.world.record(.failed(.setAlarm, error))
        }
    }

    /// A reminder partway only rings. The timer it belongs to counts down already.
    private func add(_ timer: KitchenTimer, name: String, _ app: AppModel) async {
        do {
            let counts = !timer.isReminder
            try await app.world.alarms.set(timer.alarmID, name: name, end: timer.end, countsDown: counts)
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
    @State private var keeper = AlarmKeeper.main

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
    /// The app itself has a timer to sound, now or later.
    @State private var sounds = false
    /// The ones that VoiceOver has said are done.
    @State private var said: Set<UUID> = []

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            // On its own: three quick taps on +1 min would cancel it halfway, when the old alarm is gone already.
            .onChange(of: timers.map(\.alarmID), initial: true) { Task { await keeper.match(app) } }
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
        keeper.isCooking || sounds
    }

    private var soundsNeeded: [Date] {
        // Inactive is also when iOS asks about alarms, over the app.
        (keeper.canRing && !keeper.isAsking) || scenePhase == .background ? [] : timers.map(\.end)
    }

    /// The sound doesn't tell which one it is. iOS says it itself for the ones it rings for.
    private func sayWhatIsDone() {
        let now = app.world.now()
        for timer in timers where timer.end <= now && now.timeIntervalSince(timer.end) < 60 {
            guard said.insert(timer.alarmID).inserted else { continue }
            app.world.announce(String(localized: .Timers.announceDone(name: timer.fullName(among: timers))))
        }
    }

    /// Makes a sound every two seconds in the minute after each timer ends, or until it's stopped. Starts again
    /// whenever the timers change, and goes on with what still has to sound.
    private func sound() async {
        let ends = soundsNeeded
        sounds = true
        do {
            while let wait = Chime.wait(ends, now: app.world.now()) {
                if wait == 0 {
                    app.world.chime()
                    sayWhatIsDone()
                }
                try await Task.sleep(for: .seconds(max(wait, 2)))
            }
            sounds = false
        } catch {
            return // The timers changed. This has started again, and says itself when it's done.
        }
    }
}
