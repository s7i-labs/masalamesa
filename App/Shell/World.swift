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
    var recipes: any RecipeSource
    /// Whether the screen stays on while nobody touches it.
    var keepAwake: (Bool) -> Void
    /// One short sound, for a timer that iOS may not ring for.
    var chime: () -> Void
    /// VoiceOver says it, whatever it was reading. Nothing happens without VoiceOver.
    var announce: (String) -> Void
    /// Shows iOS's print screen for a page in HTML.
    var print: (_ title: String, _ page: String) -> Void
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
                recipes: WebsiteRecipes(),
                keepAwake: { UIApplication.shared.isIdleTimerDisabled = $0 },
                chime: { AudioServicesPlayAlertSound(1005) },
                announce: { AccessibilityNotification.Announcement($0).post() },
                print: showPrinter,
                record: EventLog.record
            )
        #endif
    }

    private static func showPrinter(_ title: String, _ page: String) {
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = title
        let text = UIMarkupTextPrintFormatter(markupText: page)
        // Half an inch, as most printers can't go nearer to the edge.
        text.perPageContentInsets = UIEdgeInsets(top: 36, left: 36, bottom: 36, right: 36)
        let printer = UIPrintInteractionController.shared
        printer.printInfo = info
        printer.printFormatter = text
        printer.present(animated: true)
    }
}

/// The alarms iOS rings for the app, even when the phone is locked or another app is open.
protocol Alarms: AnyObject {
    var permission: AlarmPermission { get }
    /// Shows iOS's question, which it asks only once.
    func ask() async throws -> AlarmPermission
    /// Those still to ring, and those ringing.
    func all() throws -> Set<UUID>
    /// - Parameter countsDown: whether the Lock Screen and the Dynamic Island show it before it rings.
    func set(_ id: UUID, name: String, end: Date, countsDown: Bool) async throws
    /// Also silences it.
    func remove(_ id: UUID) throws
}

nonisolated enum AlarmPermission {
    case notAsked, allowed, refused
}

#if !targetEnvironment(macCatalyst)
    final class SystemAlarms: Alarms {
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

        func set(_ id: UUID, name: String, end: Date, countsDown: Bool) async throws {
            // What's stopped on iOS's alarm is stopped in the app too, and one more minute is a tap away there. Ringing
            // matters more than that: if iOS doesn't take it, a plain one.
            do {
                try await schedule(id, name, end, countsDown, isPlain: false)
            } catch {
                try await schedule(id, name, end, countsDown, isPlain: true)
            }
        }

        private func schedule(
            _ id: UUID, _ name: String, _ end: Date, _ countsDown: Bool, isPlain: Bool
        ) async throws {
            let attributes = Self.attributes(name: name, countsDown: countsDown, isPlain: isPlain)
            let stop = isPlain ? nil : CancelTimerIntent(alarm: id)
            let more = isPlain ? nil : AddMinuteIntent(alarm: id)
            // The widget draws the countdown. iOS starts it now, so it takes how long is left.
            _ = try await manager.schedule(id: id, configuration: countsDown
                ? .timer(
                    duration: max(1, end.timeIntervalSinceNow), attributes: attributes,
                    stopIntent: stop, secondaryIntent: more
                )
                : .alarm(schedule: .fixed(end), attributes: attributes, stopIntent: stop, secondaryIntent: more))
        }

        /// iOS takes 4 KB at most, and refuses the countdown if it's more. A colour with a light and a dark version is
        /// 7 KB by itself, so this one is plain. It's drawn on black.
        static func attributes(name: String, countsDown: Bool, isPlain: Bool) -> AlarmAttributes<TimerAlarm> {
            let name = name.count > 40 ? name.prefix(39).trimmingCharacters(in: .whitespaces) + "…" : name
            // Every text brings the app's path along, twice. This one goes without: it's the words themselves.
            let words = LocalizedStringResource(
                "addMinute", defaultValue: "\(String(localized: .Timers.addMinute))",
                bundle: .atURL(URL(filePath: "/"))
            )
            let more = isPlain ? nil : AlarmButton(text: words, textColor: .white, systemImageName: "plus")
            let behavior = isPlain ? nil : AlarmPresentation.Alert.SecondaryButtonBehavior.custom
            let alert = if #available(iOS 26.1, *) {
                AlarmPresentation.Alert(title: "\(name)", secondaryButton: more, secondaryButtonBehavior: behavior)
            } else {
                AlarmPresentation.Alert(
                    title: "\(name)",
                    stopButton: AlarmButton(text: .Timers.stop, textColor: .white, systemImageName: "stop.fill"),
                    secondaryButton: more, secondaryButtonBehavior: behavior
                )
            }
            let countdown = countsDown ? AlarmPresentation.Countdown(title: "\(name)") : nil
            return AlarmAttributes(
                presentation: AlarmPresentation(alert: alert, countdown: countdown),
                metadata: TimerAlarm(name: name), tintColor: Color(red: 1, green: 0.72, blue: 0.17)
            )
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

/// The recipes on the website, and the copy of them on the device.
protocol RecipeSource: AnyObject {
    /// Nil if this version of the app hasn't downloaded any.
    func saved() throws -> Data?
    func save(_ data: Data) throws
    /// Changes when any recipe does.
    /// - Parameter isAsked: whether someone asked for it, so that it goes ahead in Low Data Mode too.
    func hash(isAsked: Bool) async throws -> String
    func download(isAsked: Bool) async throws -> Data
}

/// Asks for two public files and says nothing about the person: no cookies, no ID, and not which version of
/// the app or iOS it is.
/// The copy is in Caches. That isn't backed up, and iOS may clear it. Then the app's own recipes are there.
final class WebsiteRecipes: RecipeSource {
    private let folder: URL
    private let version: String
    private static let limit = 2_000_000

    init(folder: URL = .cachesDirectory.appending(path: "Recipes"), version: String = AppInfo.version) {
        self.folder = folder
        self.version = version
    }

    private var file: URL {
        folder.appending(path: "\(version).json")
    }

    func saved() throws -> Data? {
        FileManager.default.fileExists(atPath: file.path) ? try Data(contentsOf: file) : nil
    }

    /// Takes the place of what earlier versions left.
    func save(_ data: Data) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        for old in files.filter({ $0.lastPathComponent != file.lastPathComponent }) {
            try FileManager.default.removeItem(at: old)
        }
    }

    func hash(isAsked: Bool) async throws -> String {
        // What can't be read is no hash, so the recipes are downloaded.
        try await String(bytes: fetch(AppInfo.recipesHash, isAsked, seconds: 8), encoding: .utf8)?.trimmed ?? ""
    }

    func download(isAsked: Bool) async throws -> Data {
        try await fetch(AppInfo.recipes, isAsked, seconds: 30)
    }

    private func fetch(_ url: URL?, _ isAsked: Bool, seconds: TimeInterval) async throws -> Data {
        guard let url else { throw URLError(.badURL) }
        let settings = URLSessionConfiguration.ephemeral
        settings.httpCookieStorage = nil
        settings.httpAdditionalHeaders = ["User-Agent": "MasalaMesa", "Accept-Language": "en"]
        settings.timeoutIntervalForResource = seconds
        // Not by itself in Low Data Mode. Recipes can wait.
        settings.allowsConstrainedNetworkAccess = isAsked
        let session = URLSession(configuration: settings, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        guard data.count <= Self.limit else { throw URLError(.dataLengthExceedsMaximum) }
        return data
    }

    /// Only the app's own website is asked, whatever it answers.
    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        nonisolated func urlSession(
            _: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse,
            newRequest _: URLRequest
        ) async -> URLRequest? {
            nil
        }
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
