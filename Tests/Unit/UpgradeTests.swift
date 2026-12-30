import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

/// The sample as an older version might have saved it, before it had a day.
private enum OlderModels: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Sample.self]
    }

    @Model
    final class Sample {
        var title: String = ""

        init(title: String) {
            self.title = title
        }
    }
}

/// How saved data survives an update, in every app. What this app's own first release saved is checked in the
/// `<Name>UpgradeTests` of each feature that saves something.
struct UpgradeTests {
    @Test func aNewPropertyWithADefaultNeedsNoNewVersion() throws {
        let folder = try TestFolder()
        let file = folder.url.appending(path: "Saved.store")
        // The old database is closed when this ends.
        try autoreleasepool {
            let context = try ModelContext(Storage.open(file, OlderModels.self, plan: nil))
            context.insert(OlderModels.Sample(title: "Kept"))
            try context.save()
        }
        let app = AppModel.sample(.isolated(storeFile: file))
        let samples = try app.context().fetch(FetchDescriptor<Sample>())
        #expect(samples.map(\.title) == ["Kept"])
        #expect(samples.map(\.dayText) == [""])
    }
}
