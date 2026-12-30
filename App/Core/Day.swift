import Foundation

/// A plain day, not a moment, so it stays the same day in every time zone. Saved as text, such as 2027-03-02.
nonisolated struct Day: Hashable, Comparable {
    let year: Int
    let month: Int
    let day: Int

    init?(_ text: String) {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1 ... 9999).contains(parts[0]), (1 ... 12).contains(parts[1]),
              (1 ... 31).contains(parts[2]) else { return nil }
        (year, month, day) = (parts[0], parts[1], parts[2])
    }

    init(_ date: Date, in calendar: Calendar) {
        let parts = Self.gregorian(calendar).dateComponents([.year, .month, .day], from: date)
        (year, month, day) = (parts.year ?? 1, parts.month ?? 1, parts.day ?? 1)
    }

    /// Saved text sorts in the order of the days.
    var text: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Noon, which every day has: some time zones skip midnight when their clocks change.
    func date(in calendar: Calendar) -> Date {
        let parts = DateComponents(year: year, month: month, day: day, hour: 12)
        return Self.gregorian(calendar).date(from: parts) ?? .distantPast
    }

    /// As the person reads it, such as Mar 2, 2027.
    func shown(in calendar: Calendar) -> String {
        date(in: calendar).formatted(Date.FormatStyle(
            date: .abbreviated, time: .omitted, locale: calendar.locale ?? .current, calendar: calendar,
            timeZone: calendar.timeZone
        ))
    }

    static func < (one: Day, other: Day) -> Bool {
        (one.year, one.month, one.day) < (other.year, other.month, other.day)
    }

    /// Always Gregorian, so that what's saved reads the same if the phone's calendar changes.
    private static func gregorian(_ calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }
}
