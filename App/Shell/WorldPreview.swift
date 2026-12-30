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
                recipes: PretendRecipes(),
                keepAwake: { _ in },
                chime: {},
                announce: { _ in },
                print: { _, _ in },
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
        /// The names of those on the Lock Screen and in the Dynamic Island.
        var countingDown: [UUID: String] = [:]
        var failure: (any Error)?
        /// What happens while iOS's question is on the screen.
        var duringAsk: (() -> Void)?
        /// What someone does in the app while iOS sets an alarm.
        var duringSet: (() -> Void)?

        func ask() async throws -> AlarmPermission {
            timesAsked += 1
            duringAsk?()
            permission = answer
            return answer
        }

        func all() throws -> Set<UUID> {
            Set(ringing.keys)
        }

        func set(_ id: UUID, name: String, end: Date, countsDown: Bool) async throws {
            duringSet?()
            if let failure { throw failure }
            ringing[id] = end
            countingDown[id] = countsDown ? name : nil
        }

        func remove(_ id: UUID) throws {
            ringing[id] = nil
            countingDown[id] = nil
        }
    }

    /// A website with nothing on it, until a test puts something there.
    final class PretendRecipes: RecipeSource {
        var website: Data?
        var copy: Data?
        /// For the hash, and for the recipes.
        var timesAsked = 0, timesDownloaded = 0
        /// What else happens while the download takes its time.
        var meanwhile: () -> Void = {}

        func saved() throws -> Data? {
            copy
        }

        func save(_ data: Data) throws {
            copy = data
        }

        func hash(isAsked _: Bool) async throws -> String {
            timesAsked += 1
            guard let website else { throw URLError(.notConnectedToInternet) }
            return RecipeList.hash(of: website)
        }

        func download(isAsked _: Bool) async throws -> Data {
            timesDownloaded += 1
            meanwhile()
            guard let website else { throw URLError(.notConnectedToInternet) }
            return website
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
