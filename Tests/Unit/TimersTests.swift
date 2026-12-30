import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

struct ChimeTests {
    @Test func eachTimerSoundsForAMinuteWhateverElseHappens() {
        let now = Date(timeIntervalSince1970: 1_804_010_000)
        func wait(_ seconds: TimeInterval...) -> TimeInterval? {
            Chime.wait(seconds.map { now.addingTimeInterval($0) }, now: now)
        }
        #expect(wait(30, 90) == 30)
        #expect(wait(0) == 0)
        #expect(wait(-70, -20, 90) == 0)
        #expect(wait(-70, 90) == 90)
        #expect(wait(-70) == nil && wait() == nil)
    }
}

struct CountdownTests {
    private let now = Date(timeIntervalSince1970: 1_804_009_260)

    private func countdown(_ seconds: TimeInterval) -> Countdown {
        Countdown(end: now.addingTimeInterval(seconds), now: now)
    }

    @Test func itReadsLikeAClock() {
        #expect(countdown(245).clock == "4:05")
        #expect(countdown(3729).clock == "1:02:09")
        // Not 0:00 before it's done.
        #expect(countdown(0.2).clock == "0:01")
        #expect(!countdown(0.2).isDone)
        #expect(countdown(0).isDone)
        #expect(countdown(-65.5).over == 65)
        #expect(Countdown.words(245) == "4 minutes, 5 seconds")
    }

    @Test func anotherMinuteCountsFromNowOnceItIsDone() {
        #expect(Countdown.addingMinute(to: now.addingTimeInterval(30), now: now) == now.addingTimeInterval(90))
        #expect(Countdown.addingMinute(to: now.addingTimeInterval(-500), now: now) == now.addingTimeInterval(60))
    }

    @Test func alarmsBecomeWhatTheTimersAre() {
        let (new, kept, done, stopped) = (UUID(), UUID(), UUID(), UUID())
        let timers = [(new, 60.0), (kept, 60), (done, -5)].map { AlarmChanges.Wanted(id: $0.0, end: now + $0.1) }
        let changes = AlarmChanges(timers: timers, alarms: [kept, done, stopped], now: now)
        #expect(changes.add == [new])
        #expect(changes.remove == [stopped])
        #expect(AlarmChanges(timers: timers, alarms: [], now: now).add == [new, kept])
    }
}

struct AlarmKeeperTests {
    private let recorder = Recorder()
    private let keeper = AlarmKeeper()

    private func pretend(_ app: AppModel) throws -> PretendAlarms {
        try #require(app.world.alarms as? PretendAlarms)
    }

    @Test func nobodyIsAskedBeforeTheirFirstTimer() async throws {
        let app = AppModel.test(recorder)
        let (alarms, context) = try (pretend(app), app.context())
        await keeper.match(app)
        #expect(alarms.timesAsked == 0)

        #expect(app.startTimer("Rice", minutes: 20, in: context))
        await keeper.match(app)
        #expect(alarms.timesAsked == 1)
        #expect(Array(alarms.ringing.values) == [app.world.now().addingTimeInterval(1200)])
        #expect(keeper.canRing)
    }

    /// With their hands full, they may answer only when it's done. The app has to ring until then.
    @Test func untilTheyAnswerTheAppRingsItself() async throws {
        let app = AppModel.test()
        let alarms = try pretend(app)
        var wasAsking = false
        alarms.duringAsk = { wasAsking = keeper.isAsking }
        #expect(try app.startTimer("Onion", minutes: 6, in: app.context()))
        await keeper.match(app)
        #expect(wasAsking && !keeper.isAsking && keeper.canRing)
    }

    @Test func anotherMinuteMovesTheAlarmAndStoppingRemovesIt() async throws {
        let app = AppModel.test()
        let (alarms, context) = try (pretend(app), app.context())
        #expect(app.startTimer("Rice", minutes: 20, in: context))
        await keeper.match(app)
        let timer = try #require(context.fetch(FetchDescriptor<KitchenTimer>()).first)
        #expect(app.addMinute(to: timer, in: context))
        await keeper.match(app)
        #expect(alarms.ringing == [timer.alarmID: app.world.now().addingTimeInterval(1260)])
        #expect(app.stop(timer, in: context))
        await keeper.match(app)
        #expect(alarms.ringing.isEmpty)
    }

    @Test func aReminderRingsButOnlyItsTimerCountsDown() async throws {
        let app = AppModel.test()
        let (alarms, context) = try (pretend(app), app.context())
        let source = KitchenTimer.source("quesadillas", step: 5)
        let end = app.world.now().addingTimeInterval(360)
        context.insert(KitchenTimer(name: "Quesadillas", end: end, source: source))
        context.insert(KitchenTimer(name: "Flip them", end: end.addingTimeInterval(-180), source: source + "!"))
        #expect(app.save(context))
        await keeper.match(app)
        #expect(alarms.ringing.count == 2)
        #expect(Array(alarms.countingDown.values) == ["Quesadillas"])
    }

    @Test func theButtonsOnTheLockScreenDoTheSame() async throws {
        let app = AppModel.test()
        let (alarms, context) = try (pretend(app), app.context())
        #expect(app.startTimer("Rice", minutes: 20, in: context))
        await keeper.match(app)
        let timer = try #require(context.fetch(FetchDescriptor<KitchenTimer>()).first)
        await app.addMinute(toAlarm: timer.alarmID, keeper)
        #expect(alarms.ringing == [timer.alarmID: app.world.now().addingTimeInterval(1260)])

        // iOS refuses, so the old alarm has to stay.
        alarms.failure = CocoaError(.featureUnsupported)
        await app.addMinute(toAlarm: timer.alarmID, keeper)
        #expect(alarms.ringing == [timer.alarmID: app.world.now().addingTimeInterval(1260)])
        #expect(timer.end == app.world.now().addingTimeInterval(1260))

        // A card that's out of date does nothing.
        await app.cancel(alarm: UUID(), keeper)
        #expect(alarms.ringing.count == 1)
        await app.cancel(alarm: timer.alarmID, keeper)
        #expect(alarms.ringing.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 0)
    }

    /// On iOS's own alarm, which has rung.
    @Test func oneMoreMinuteAfterItRangIsNeverLost() async throws {
        let app = AppModel.test()
        let (alarms, context) = try (pretend(app), app.context())
        let (now, minute) = (app.world.now(), app.world.now().addingTimeInterval(60))
        let rice = KitchenTimer(name: "Rice", end: now, source: "rice/1")
        context.insert(rice)
        alarms.permission = .allowed
        // iOS stops it first, and then asks for the minute. Only the first time.
        let old = rice.alarmID
        await app.cancel(alarm: old, keeper)
        for _ in 0 ..< 2 { await app.addMinute(toAlarm: old, keeper) }
        let new = try #require(context.fetch(FetchDescriptor<KitchenTimer>()).first)
        #expect(new.name == "Rice" && new.source == "rice/1")
        #expect(alarms.ringing == [new.alarmID: minute])

        // iOS takes no new alarm. The app still counts.
        new.end = now
        alarms.failure = CocoaError(.featureUnsupported)
        await app.addMinute(toAlarm: new.alarmID, keeper)
        #expect(new.end == minute && !keeper.canRing)
    }

    @Test func aTimerThatIsCancelledWhileItGetsAMinuteStaysCancelled() async throws {
        let app = AppModel.test()
        let (alarms, context) = try (pretend(app), app.context())
        #expect(app.startTimer("Rice", minutes: 20, in: context))
        await keeper.match(app)
        let timer = try #require(context.fetch(FetchDescriptor<KitchenTimer>()).first)
        alarms.duringSet = { #expect(app.stop(timer, in: context)) }
        await app.addMinute(toAlarm: timer.alarmID, keeper)
        #expect(alarms.ringing.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<KitchenTimer>()) == 0)
    }

    @Test func twoMarinadesSayWhichDishTheyAreFor() {
        let end = Date.distantPast
        let tacos = KitchenTimer(name: "Marinade", end: end, source: "paneer-tikka-tacos#1")
        let quesadillas = KitchenTimer(name: "Marinade", end: end, source: "chicken-tikka-quesadillas#1")
        let rice = KitchenTimer(name: "Rice", end: end)
        #expect(tacos.dish(among: [tacos]) == nil)
        #expect(tacos.dish(among: [tacos, quesadillas]) == "Paneer Tikka Tacos")
        #expect(rice.dish(among: [rice, tacos]) == nil)
    }

    @Test func deletingEverythingLeavesNoAlarmBehind() async throws {
        let app = AppModel.test()
        let alarms = try pretend(app)
        #expect(try app.startTimer("Rice", minutes: 20, in: app.context()))
        await keeper.match(app)
        #expect(app.deleteEverything())
        await keeper.match(app)
        #expect(alarms.ringing.isEmpty)
    }

    @Test func itSaysWhenItCannotRing() async throws {
        let app = AppModel.test(recorder)
        let alarms = try pretend(app)
        alarms.answer = .refused
        #expect(try app.startTimer("Rice", minutes: 20, in: app.context()))
        await keeper.match(app)
        #expect(!keeper.canRing && alarms.ringing.isEmpty)

        // Allowed after all, in Settings, but now iOS has no room for more.
        alarms.permission = .allowed
        alarms.failure = CocoaError(.featureUnsupported)
        await keeper.match(app)
        #expect(!keeper.canRing)
        #expect(recorder.events.contains(.failed(.setAlarm, CocoaError(.featureUnsupported))))

        alarms.failure = nil
        await keeper.match(app)
        #expect(keeper.canRing && alarms.ringing.count == 1)
    }

    @Test func lastNightsTimersAreGoneInTheMorning() throws {
        let app = AppModel.test()
        let context = try app.context()
        for hours in [-10.0, -0.5, 1] {
            context.insert(KitchenTimer(name: "\(hours)", end: app.world.now().addingTimeInterval(hours * 3600)))
        }
        #expect(app.save(context))
        app.removeOldTimers(in: context)
        #expect(try Set(context.fetch(FetchDescriptor<KitchenTimer>()).map(\.name)) == ["-0.5", "1.0"])
    }
}
