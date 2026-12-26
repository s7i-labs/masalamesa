import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

struct SavedDataTests {
    private let recorder = Recorder()

    /// SwiftData adds models by itself when another one refers to them. This finds one that no feature lists.
    @Test func everythingInTheDatabaseIsListedByAFeature() throws {
        let listed = Set(AllFeatures.list.flatMap(\.saved).map { String(describing: $0.model) })
        let saved = try #require(AppModel.test().store).schema.entities.map(\.name)
        #expect(Set(saved) == listed)
    }

    @Test func theCopyHasEverythingAndDeletingLeavesNothing() throws {
        let app = AppModel.sample()
        let context = try app.context()
        context.insert(Sample(title: "First"))
        #expect(app.save(context))
        app.settings[SampleFeature.isOn] = false

        let copy = try #require(app.savedCopy())
        #expect(copy.title.hasSuffix(" 2027-03-02"))
        #expect(copy.text.contains("Samples\n\n2027-03-04 First\n"))
        #expect(copy.text.contains("Sample setting: Off"))

        #expect(app.deleteEverything())
        #expect(try context.fetchCount(FetchDescriptor<Sample>()) == 0)
        #expect(app.world.settings.allKeys.isEmpty)
        #expect(app.settings[SampleFeature.isOn])
    }

    /// The same for whatever this app saves.
    @Test func everyKindIsInTheCopyAndCanBeDeleted() throws {
        let app = AppModel.test()
        let context = try app.context()
        AllFeatures.list.forEach { $0.addSample(to: context) }
        #expect(app.save(context))
        let copy = try #require(app.savedCopy())
        let kinds = AllFeatures.list.flatMap(\.saved)
        for kind in kinds {
            let lines = try kind.lines(context)
            #expect(!lines.isEmpty, "Add a sample of \(kind.model) in its feature's addSample")
            #expect(lines.allSatisfy(copy.text.contains))
        }
        #expect(app.deleteEverything())
        for kind in kinds {
            #expect(try kind.lines(context).isEmpty)
        }
    }

    @Test func aDatabaseThatCannotBeOpenedCanStillBeDeleted() throws {
        let folder = try TestFolder()
        let file = folder.url.appending(path: "Saved.store")
        try Data("This isn't a database".utf8).write(to: file)

        let app = AppModel.sample(.isolated(storeFile: file) { [recorder] in recorder.events.append($0) })
        #expect(app.store == nil)
        #expect(app.savedCopy() == nil)
        guard case .failed(.openStore, _, _) = recorder.events.first else {
            Issue.record("It didn't say so: \(recorder.events)")
            return
        }
        #expect(app.deleteEverything())
        #expect(app.store != nil)
        #expect(recorder.events.suffix(2) == [.deletedEverything, .storeOpened])
    }

    /// iOS can start the app before the phone is first unlocked, when nothing saved can be read.
    @Test func settingsAreReadAgainWhenTheAppOpens() {
        let app = AppModel.sample()
        app.world.settings.set(false, forKey: "setting.sample.isOn")
        #expect(app.settings[SampleFeature.isOn])
        app.becameActive()
        #expect(!app.settings[SampleFeature.isOn])
    }

    @Test func startingFreshDeletesWhatWasSaved() throws {
        let folder = try TestFolder()
        let world = World.isolated(storeFile: folder.url.appending(path: "Saved.store"))
        let old = AppModel.sample(world)
        old.settings[SampleFeature.isOn] = false
        let new = AppModel.sample(world, LaunchOptions(["-startFresh", "YES"]))
        #expect(new.settings[SampleFeature.isOn])
        #expect(new.store != nil)
    }
}

/// The String Catalogs as they're built, in English.
struct WordingTests {
    @Test func everyKeyHasWords() throws {
        let bundle = Bundle(for: AppModel.self)
        let folder = try #require(bundle.url(forResource: "en", withExtension: "lproj"))
        let tables = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "strings" }
        #expect(tables.count >= 2)
        for table in tables {
            let words = try #require(NSDictionary(contentsOf: table) as? [String: String])
            for (key, text) in words {
                #expect(!text.isEmpty && text != key, "\(table.lastPathComponent): \(key)")
            }
        }
    }
}
