import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

/// The model exactly as the first release had it. Each feature that saves something needs a file like this one.
/// Before that release, change this copy along with the app. After it, never: see "When saved data changes" in
/// docs/testing.md.
private enum Version1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Item.self]
    }

    @Model
    final class Item {
        var title: String = ""
        var dayText: String = ""

        init(title: String, dayText: String) {
            self.title = title
            self.dayText = dayText
        }
    }
}

struct ItemsUpgradeTests {
    @Test func whatTheFirstReleaseSavedStillOpens() throws {
        let folder = try TestFolder()
        let file = folder.url.appending(path: "Saved.store")
        try save(to: file)

        let recorder = Recorder()
        let app = AppModel.test(recorder, storeFile: file)
        #expect(recorder.events == [.storeOpened], "People who update would lose what they saved")
        let items = try app.context().fetch(FetchDescriptor<Item>())
        #expect(items.map(\.title) == ["Dentist"])
        #expect(items.map(\.day) == [Day("2027-03-04")])
    }

    /// The old database is closed when this ends.
    private func save(to file: URL) throws {
        let schema = Schema(versionedSchema: Version1.self)
        let place = ModelConfiguration(schema: schema, url: file, cloudKitDatabase: .none)
        let context = try ModelContext(ModelContainer(for: schema, configurations: place))
        context.insert(Version1.Item(title: "Dentist", dayText: "2027-03-04"))
        try context.save()
    }
}
