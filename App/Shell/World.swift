import AudioToolbox
import OSLog
import SwiftUI
#if !targetEnvironment(macCatalyst)
    import AlarmKit
#endif

/// Everything outside the app that it reads or changes. No other file may name the system's own: `kit/rules` checks.
/// Unit tests and screenshots use `World.isolated` instead, which touches nothing.
struct World {
    var now: () -> Date
    var calendar: () -> Calendar
    var settings: any KeyValueStorage
    /// Where the database is. Nil keeps it in memory.
    var storeFile: URL?
    var alarms: any Alarms
    /// Whether the screen stays on while nobody touches it.
    var keepAwake: (Bool) -> Void
    /// One short sound, for a timer that iOS may not ring for.
    var chime: () -> Void
    var record: (AppEvent) -> Void

    /// The real one, for the app on a phone or in a simulator.
    static func live() -> World {
        #if targetEnvironment(macCatalyst)
            fatalError("Unit tests need World.isolated. This one would touch the Mac's own settings and files")
        #else
            World(
                now: { .now },
                calendar: { .autoupdatingCurrent },
                settings: UserDefaults.standard,
                storeFile: .applicationSupportDirectory.appending(path: "Saved.store"),
                alarms: SystemAlarms(),
                keepAwake: { UIApplication.shared.isIdleTimerDisabled = $0 },
                chime: { AudioServicesPlayAlertSound(1005) },
                record: EventLog.record
            )
        #endif
    }
}

/// The alarms iOS rings for the app, even when the phone is locked or another app is open.
protocol Alarms: AnyObject {
    var permission: AlarmPermission { get }
    /// Shows iOS's question, which it asks only once.
    func ask() async throws -> AlarmPermission
    /// Those still to ring, and those ringing.
    func all() throws -> Set<UUID>
    func set(_ id: UUID, name: String, end: Date) async throws
    /// Also silences it.
    func remove(_ id: UUID) throws
}

nonisolated enum AlarmPermission {
    case notAsked, allowed, refused
}

#if !targetEnvironment(macCatalyst)
    final class SystemAlarms: Alarms {
        private nonisolated struct NoMetadata: AlarmMetadata {}

        /// Apple hasn't marked it as safe to share, though it's one for the whole app.
        private nonisolated(unsafe) let manager = AlarmManager.shared

        var permission: AlarmPermission {
            AlarmPermission(manager.authorizationState)
        }

        func ask() async throws -> AlarmPermission {
            try await AlarmPermission(manager.requestAuthorization())
        }

        func all() throws -> Set<UUID> {
            try Set(manager.alarms.map(\.id))
        }

        /// At a fixed time, not as AlarmKit's own countdown: that one needs a widget for the Lock Screen.
        func set(_ id: UUID, name: String, end: Date) async throws {
            let alert = if #available(iOS 26.1, *) {
                AlarmPresentation.Alert(title: "\(name)")
            } else {
                AlarmPresentation.Alert(title: "\(name)", stopButton: AlarmButton(
                    text: .Timers.stop, textColor: .white, systemImageName: "stop.fill"
                ))
            }
            let attributes = AlarmAttributes<NoMetadata>(
                presentation: AlarmPresentation(alert: alert), tintColor: .marigold
            )
            _ = try await manager.schedule(id: id, configuration: .alarm(schedule: .fixed(end), attributes: attributes))
        }

        func remove(_ id: UUID) throws {
            let isRinging = try manager.alarms.contains { $0.id == id && $0.state == .alerting }
            if isRinging { try manager.stop(id: id) } else { try manager.cancel(id: id) }
        }
    }

    private extension AlarmPermission {
        nonisolated init(_ state: AlarmManager.AuthorizationState) {
            self = switch state {
            case .authorized: .allowed
            case .denied: .refused
            default: .notAsked
            }
        }
    }
#endif

extension UserDefaults: KeyValueStorage {
    var allKeys: [String] {
        Array(dictionaryRepresentation().keys)
    }
}

/// The files of a database at a given place, which is never a folder anyone else uses.
enum StoreFiles {
    /// A new phone has no Application Support folder until an app makes its own.
    static func makeFolder(for store: URL) throws {
        let folder = store.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    /// Recent changes are in files beside the store, and large data such as photos is in a hidden folder.
    static func delete(_ store: URL) throws {
        let folder = store.deletingLastPathComponent()
        let name = store.lastPathComponent
        let large = "." + store.deletingPathExtension().lastPathComponent + "_SUPPORT"
        for file in [name, name + "-wal", name + "-shm", large] {
            let url = folder.appending(path: file)
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
        }
    }
}

/// Where events go: the phone's log, and in debug builds also a file, which `kit/lane events` prints.
enum EventLog {
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "app", category: "events")

    static func record(_ event: AppEvent) {
        log.notice("\(String(describing: event), privacy: .public)")
        #if DEBUG
            append("\(Date.now.formatted(.iso8601)) \(event)\n")
        #endif
    }

    #if DEBUG
        private static func append(_ line: String) {
            let url = URL.cachesDirectory.appending(path: "events.log")
            do {
                if !FileManager.default.fileExists(atPath: url.path) { try Data().write(to: url) }
                let file = try FileHandle(forWritingTo: url)
                try file.seekToEnd()
                try file.write(contentsOf: Data(line.utf8))
                try file.close()
            } catch {
                log.error("Couldn't write events.log: \(error)")
            }
        }
    #endif
}
