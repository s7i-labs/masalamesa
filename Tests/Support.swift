import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

/// Keeps what the app says it did: `#expect(recorder.events == [.storeOpened, .saved])`
final class Recorder {
    var events: [AppEvent] = []
}

/// A folder of the test's own, removed when the test ends.
final class TestFolder {
    let url = URL.temporaryDirectory.appending(path: "MasalaMesa-test-\(UUID())", directoryHint: .isDirectory)

    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    isolated deinit {
        try? FileManager.default.removeItem(at: url)
    }

    var files: [String] {
        get throws { try FileManager.default.contentsOfDirectory(atPath: url.path) }
    }
}

/// A kind of thing and a setting of the tests' own, for what's the same in every app. So these tests stay as they are
/// when the app's features come and go.
@Model
final class Sample {
    var title: String = ""
    var dayText: String = ""

    init(title: String, dayText: String = "2027-03-04") {
        self.title = title
        self.dayText = dayText
    }
}

struct SampleFeature: FeatureParts {
    static let isOn = Setting(key: "sample.isOn", usual: true, label: "Sample setting") { $0 ? "On" : "Off" }

    nonisolated var saved: [SavedKind] {
        [SavedKind(Sample.self, title: "Samples", sort: [SortDescriptor(\.dayText)]) { "\($0.dayText) \($0.title)" }]
    }

    var settings: [any AnySetting] {
        [Self.isOn]
    }
}

nonisolated enum SampleModels: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Sample.self]
    }
}

extension AppModel {
    /// With only the sample feature.
    static func sample(_ world: World = .isolated(), _ options: LaunchOptions = LaunchOptions()) -> AppModel {
        AppModel(world: world, options: options, features: [SampleFeature()]) {
            try Storage.open($0, SampleModels.self, plan: nil)
        }
    }

    /// With the app's own features.
    static func test(_ recorder: Recorder = Recorder(), storeFile: URL? = nil) -> AppModel {
        AppModel(world: .isolated(storeFile: storeFile) { recorder.events.append($0) })
    }

    func context() throws -> ModelContext {
        try #require(store).mainContext
    }
}
