import Foundation

/// How a timer stands at some moment.
nonisolated struct Countdown: Equatable {
    /// Whole seconds until the end, rounded up so that it says 0:00 only when it's done.
    let left: Int
    /// Whole seconds since the end.
    let over: Int

    init(end: Date, now: Date) {
        let seconds = end.timeIntervalSince(now)
        left = max(0, Int(seconds.rounded(.up)))
        over = max(0, Int((-seconds).rounded(.down)))
    }

    var isDone: Bool {
        left == 0
    }

    /// Such as 4:05 or 1:02:09.
    var clock: String {
        let duration = Duration.seconds(left)
        return left < 3600
            ? duration.formatted(.time(pattern: .minuteSecond))
            : duration.formatted(.time(pattern: .hourMinuteSecond))
    }

    /// In words, such as "4 minutes, 5 seconds", for VoiceOver.
    static func words(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }

    /// Another minute from now if it's done, or else a minute later.
    static func addingMinute(to end: Date, now: Date) -> Date {
        max(end, now).addingTimeInterval(60)
    }
}

/// What to change so that iOS's alarms are exactly the timers that are running.
nonisolated struct AlarmChanges: Equatable {
    struct Wanted: Equatable {
        let id: UUID
        let end: Date
    }

    let add: [UUID]
    let remove: Set<UUID>

    init(timers: [Wanted], alarms: Set<UUID>, now: Date) {
        add = timers.filter { $0.end > now && !alarms.contains($0.id) }.map(\.id)
        // One that's done but still in the app is left alone: it may be ringing.
        remove = alarms.subtracting(timers.map(\.id))
    }
}

/// When the app itself has to make a sound, because iOS may not ring.
nonisolated enum Chime {
    /// Zero in the minute after any of them ends, or else the seconds until the next one does. Nil if none is left.
    static func wait(_ ends: [Date], now: Date) -> TimeInterval? {
        if ends.contains(where: { (0 ..< 60).contains(now.timeIntervalSince($0)) }) { return 0 }
        return ends.filter { $0 > now }.min()?.timeIntervalSince(now)
    }
}
