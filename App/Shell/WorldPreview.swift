#if DEBUG
    import Foundation

    extension World {
        /// For unit tests and screenshots: always the same moment, settings in a dictionary and a database in memory.
        static func isolated(
            now: Date = Date(timeIntervalSince1970: 1_804_009_260), // Tuesday 2 March 2027, 9:41 in the morning
            storeFile: URL? = nil,
            record: @escaping (AppEvent) -> Void = { _ in }
        ) -> World {
            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = Locale(identifier: "en_US")
            calendar.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .gmt
            return World(
                now: { now },
                calendar: { [calendar] in calendar },
                settings: InMemoryStorage(),
                storeFile: storeFile,
                alarms: PretendAlarms(),
                keepAwake: { _ in },
                chime: {},
                record: record
            )
        }
    }

    /// Rings for nobody. Tests read what's set.
    final class PretendAlarms: Alarms {
        var permission = AlarmPermission.notAsked
        /// What the person says when they're asked.
        var answer = AlarmPermission.allowed
        var timesAsked = 0
        var ringing: [UUID: Date] = [:]
        var failure: (any Error)?

        func ask() async throws -> AlarmPermission {
            timesAsked += 1
            permission = answer
            return answer
        }

        func all() throws -> Set<UUID> {
            Set(ringing.keys)
        }

        func set(_ id: UUID, name _: String, end: Date) async throws {
            if let failure { throw failure }
            ringing[id] = end
        }

        func remove(_ id: UUID) throws {
            ringing[id] = nil
        }
    }

    final class InMemoryStorage: KeyValueStorage {
        private var values: [String: Any] = [:]

        var allKeys: [String] {
            Array(values.keys)
        }

        func object(forKey key: String) -> Any? {
            values[key]
        }

        func set(_ value: Any?, forKey key: String) {
            values[key] = value
        }

        func removeObject(forKey key: String) {
            values[key] = nil
        }
    }
#endif
