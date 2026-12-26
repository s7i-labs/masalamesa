import Observation
import SwiftData
import SwiftUI

/// What every screen needs: the world outside, what's saved, and what's on. Screens get it with
/// `@Environment(AppModel.self)`.
@Observable
final class AppModel {
    @ObservationIgnored let world: World
    @ObservationIgnored let flags: Flags
    /// The ones that are on.
    @ObservationIgnored let features: [any FeatureParts]
    @ObservationIgnored private let allFeatures: [any FeatureParts]
    @ObservationIgnored private let openFile: (URL?) throws -> ModelContainer
    let settings: SavedSettings
    /// Nil if it couldn't be opened. Then nothing saved is touched, and `StoreProblemView` is shown.
    private(set) var store: ModelContainer?

    /// Tests of what every app does bring a feature of their own, and open a database with its models.
    init(
        world: World, options: LaunchOptions = LaunchOptions(),
        features allFeatures: [any FeatureParts] = AllFeatures.list,
        openFile: @escaping (URL?) throws -> ModelContainer = { try Storage.open($0) }
    ) {
        let flags = Flags(overrides: options.flags)
        self.world = world
        self.flags = flags
        self.allFeatures = allFeatures
        self.openFile = openFile
        // What's off is still saved, copied and deleted. It just isn't shown.
        features = allFeatures.filter { $0.flag.map(flags.isOn) ?? true }
        settings = SavedSettings(storage: world.settings, known: allFeatures.flatMap(\.settings))
        if options.startsFresh { startFresh() }
        openStore()
    }

    /// iOS may have launched the app before the phone was first unlocked, when nothing saved could be read.
    func becameActive() {
        settings.reload()
        if store == nil { openStore() }
    }

    private func openStore() {
        do {
            store = try openFile(world.storeFile)
            world.record(.storeOpened)
        } catch {
            world.record(.failed(.openStore, error))
        }
    }

    private func startFresh() {
        settings.deleteAll()
        do {
            if let file = world.storeFile { try StoreFiles.delete(file) }
        } catch {
            world.record(.failed(.deleteEverything, error))
        }
    }

    // MARK: - What's saved

    /// Saves now, not whenever SwiftData next does, so that a failure can be shown. Undoes the changes if it fails.
    func save(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            world.record(.saved)
            return true
        } catch {
            context.rollback()
            world.record(.failed(.save, error))
            return false
        }
    }

    /// Everything the person saved, as text they can read. Nil if some of it couldn't be read.
    func savedCopy() -> SavedCopy? {
        guard let store else { return nil }
        let day = Day(world.now(), in: world.calendar())
        do {
            let context = ModelContext(store)
            var sections = try allFeatures.flatMap(\.saved).map { kind in
                try (String(localized: kind.title), kind.lines(context))
            }
            let settings = allFeatures.flatMap(\.settings).compactMap { $0.line(in: settings) }
            sections.append((String(localized: .settingsTitle), settings))
            return SavedCopy(title: "\(AppInfo.name) \(day.text)", sections: sections)
        } catch {
            world.record(.failed(.export, error))
            return nil
        }
    }

    /// The store goes first: if it can't be deleted, the settings are still as they were.
    func deleteEverything() -> Bool {
        do {
            if let store {
                let context = store.mainContext
                try allFeatures.flatMap(\.saved).forEach { try $0.deleteAll(context) }
                try context.save()
            } else if let file = world.storeFile {
                try StoreFiles.delete(file)
            }
        } catch {
            store?.mainContext.rollback()
            world.record(.failed(.deleteEverything, error))
            return false
        }
        settings.deleteAll()
        world.record(.deletedEverything)
        if store == nil { openStore() }
        return true
    }
}
