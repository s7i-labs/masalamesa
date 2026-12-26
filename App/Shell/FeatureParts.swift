import SwiftData
import SwiftUI

/// What a feature adds to the app. It says so in its own folder, and its only shared line is in AllFeatures.swift.
protocol FeatureParts: Sendable {
    /// Its entry in app.toml. Nil once it's simply part of the app.
    var flag: Feature? { get }
    /// Every kind of thing it saves. A kind that isn't here can't be saved at all, so the saved copy and
    /// "Delete all data" never miss one.
    nonisolated var saved: [SavedKind] { get }
    var settings: [any AnySetting] { get }
    var tab: FeatureTab? { get }
    /// Runs once when the app is launched, even if that's in the background and nothing is shown.
    func start(_ app: AppModel)
    /// Sections for the Settings screen.
    func settingsRows(_ app: AppModel) -> AnyView
    /// Puts something around, behind or in place of every screen.
    func wrap(_ content: AnyView, _ app: AppModel) -> AnyView
    #if DEBUG
        /// Its screens, for screenshots and the accessibility check.
        var scenes: [PreviewScene] { get }
        /// Invented content with fixed dates.
        func addSample(to context: ModelContext)
    #endif
}

extension FeatureParts {
    var flag: Feature? {
        nil
    }

    nonisolated var saved: [SavedKind] {
        []
    }

    var settings: [any AnySetting] {
        []
    }

    var tab: FeatureTab? {
        nil
    }

    func start(_: AppModel) {}

    func settingsRows(_: AppModel) -> AnyView {
        AnyView(EmptyView())
    }

    func wrap(_ content: AnyView, _: AppModel) -> AnyView {
        content
    }

    #if DEBUG
        var scenes: [PreviewScene] {
            []
        }

        func addSample(to _: ModelContext) {}
    #endif
}

struct FeatureTab {
    let title: LocalizedStringResource
    let symbol: String
    let view: AnyView
}

/// One SwiftData model: how it's written in the saved copy, and how all of it is deleted.
nonisolated struct SavedKind {
    let model: any PersistentModel.Type
    let title: LocalizedStringResource
    let lines: @MainActor (ModelContext) throws -> [String]
    let deleteAll: @MainActor (ModelContext) throws -> Void

    init<Model: PersistentModel>(
        _ model: Model.Type, title: LocalizedStringResource, sort: [SortDescriptor<Model>],
        line: @escaping @MainActor (Model) -> String
    ) {
        self.model = model
        self.title = title
        lines = { try $0.fetch(FetchDescriptor(sortBy: sort)).map(line) }
        // One at a time, because a batch delete skips relationships.
        deleteAll = { context in try context.fetch(FetchDescriptor<Model>()).forEach(context.delete) }
    }
}

#if DEBUG
    /// Opened with `-screen <name>`.
    struct PreviewScene {
        let name: String
        var hasSample = true
        /// Settings to change first. Doing it once the screen shows would animate, and pictures would catch it halfway.
        var prepare: (AppModel) -> Void = { _ in }
        let view: (AppModel) -> AnyView
    }
#endif
