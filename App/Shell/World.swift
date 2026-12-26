import OSLog
import SwiftUI

/// Everything outside the app that it reads or changes. No other file may name the system's own: `kit/rules` checks.
/// Unit tests and screenshots use `World.isolated` instead, which touches nothing.
struct World {
    var now: () -> Date
    var calendar: () -> Calendar
    var settings: any KeyValueStorage
    /// Where the database is. Nil keeps it in memory.
    var storeFile: URL?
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
                record: EventLog.record
            )
        #endif
    }
}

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
