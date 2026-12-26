import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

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
