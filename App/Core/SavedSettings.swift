import Foundation
import Observation

/// The part of UserDefaults that settings need, so tests can use a dictionary.
protocol KeyValueStorage: AnyObject {
    var allKeys: [String] { get }
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

/// One thing the person can choose. Its feature lists it, which is what puts it in the saved copy.
/// After a release, never change a key or what its values mean.
struct Setting<Value> {
    let key: String
    /// Until the person changes it, and if what's saved makes no sense.
    let usual: Value
    /// For the saved copy.
    let label: LocalizedStringResource
    let describe: (Value) -> String
}

/// Settings of any kind of value, for lists of them.
protocol AnySetting {
    var key: String { get }
    /// The setting's line in the saved copy. Nil if the person never changed it.
    func line(in settings: SavedSettings) -> String?
}

extension Setting: AnySetting {
    func line(in settings: SavedSettings) -> String? {
        settings.isSet(key) ? "\(String(localized: label)): \(describe(settings[self]))" : nil
    }
}

/// What the person chose, saved on this phone only.
@Observable
final class SavedSettings {
    private var values: [String: Any] = [:]
    @ObservationIgnored private let storage: any KeyValueStorage
    @ObservationIgnored private let known: Set<String>
    /// Tells our keys from the ones iOS keeps beside them.
    static let prefix = "setting."

    init(storage: any KeyValueStorage, known: [any AnySetting]) {
        self.storage = storage
        self.known = Set(known.map(\.key))
        reload()
    }

    /// iOS can start the app before the phone is first unlocked, when nothing saved can be read. So this runs again
    /// when the app opens.
    func reload() {
        values = [:]
        for key in storage.allKeys where key.hasPrefix(Self.prefix) {
            values[String(key.dropFirst(Self.prefix.count))] = storage.object(forKey: key)
        }
    }

    subscript<Value>(setting: Setting<Value>) -> Value {
        get {
            check(setting.key)
            return values[setting.key] as? Value ?? setting.usual
        }
        set {
            check(setting.key)
            values[setting.key] = newValue
            storage.set(newValue, forKey: Self.prefix + setting.key)
        }
    }

    func isSet(_ key: String) -> Bool {
        values[key] != nil
    }

    /// Also what an older version saved and this one no longer knows.
    func deleteAll() {
        for key in storage.allKeys where key.hasPrefix(Self.prefix) {
            storage.removeObject(forKey: key)
        }
        values = [:]
    }

    private func check(_ key: String) {
        if !known.contains(key) {
            assertionFailure("List \(key) in its feature's settings, or it won't be in the saved copy")
        }
    }
}
