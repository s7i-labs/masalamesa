// Simulator: these use iOS's own settings and the database files as an iPhone lays them out.
import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

struct SavedFilesTests {
    @Test func whatIsSavedIsThereNextTimeAndAllOfItCanBeDeleted() throws {
        let folder = try TestFolder()
        let suite = "saved-files-test"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var world = World.isolated(storeFile: folder.url.appending(path: "New/Saved.store"))
        world.settings = defaults

        let first = AppModel.sample(world)
        try first.context().insert(Sample(title: "Kept"))
        #expect(try first.save(first.context()))
        first.settings[SampleFeature.isOn] = false

        let second = AppModel.sample(world)
        #expect(try second.context().fetch(FetchDescriptor<Sample>()).map(\.title) == ["Kept"])
        #expect(!second.settings[SampleFeature.isOn])
        #expect(second.deleteEverything())

        let third = AppModel.sample(world)
        #expect(try third.context().fetchCount(FetchDescriptor<Sample>()) == 0)
        #expect(third.settings[SampleFeature.isOn])
        #expect(!defaults.allKeys.contains { $0.hasPrefix(SavedSettings.prefix) })
    }

    @Test func aDatabaseLeavesNoFilesBehind() throws {
        let folder = try TestFolder()
        let file = folder.url.appending(path: "Saved.store")
        try autoreleasepool {
            let app = AppModel.sample(.isolated(storeFile: file))
            try app.context().insert(Sample(title: "Kept"))
            #expect(try app.save(app.context()))
        }
        #expect(try !folder.files.isEmpty)
        try StoreFiles.delete(file)
        #expect(try folder.files.isEmpty)
    }
}
