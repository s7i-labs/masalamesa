import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

/// The models exactly as the first release had them. Before that release, change this copy along with the app. After
/// it, never: see "When saved data changes" in docs/testing.md.
private enum Version1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [Favorite.self, CookingSession.self, KitchenTimer.self]
    }

    @Model
    final class Favorite {
        var recipeID: String = ""

        init(recipeID: String) {
            self.recipeID = recipeID
        }
    }

    @Model
    final class CookingSession {
        var recipeID: String = ""
        var swipes: String = ""
        var stepCount: Int = 0
        var startedAt: Date = Date.distantPast

        init(recipeID: String, swipes: String, stepCount: Int) {
            self.recipeID = recipeID
            self.swipes = swipes
            self.stepCount = stepCount
        }
    }

    @Model
    final class KitchenTimer {
        var alarmID: UUID = UUID()
        var name: String = ""
        var end: Date = Date.distantPast
        var source: String = ""

        init(name: String, end: Date) {
            self.name = name
            self.end = end
        }
    }
}

struct KitchenUpgradeTests {
    private let end = Date(timeIntervalSince1970: 1_804_010_000)

    @Test func whatTheFirstReleaseSavedStillOpens() throws {
        let folder = try TestFolder()
        let file = folder.url.appending(path: "Saved.store")
        try save(to: file)

        let recorder = Recorder()
        let app = AppModel.test(recorder, storeFile: file)
        #expect(recorder.events == [.storeOpened], "People who update would lose what they saved")
        let context = try app.context()
        #expect(try context.fetch(FetchDescriptor<Favorite>()).map(\.recipeID) == ["rajma-chili"])
        #expect(try context.fetch(FetchDescriptor<CookingSession>()).map(\.swipes) == ["ld"])
        #expect(try context.fetch(FetchDescriptor<KitchenTimer>()).map(\.end) == [end])
        // Added after the third test build.
        let recipe = try #require(RecipeBook.recipe("rajma-chili"))
        #expect(app.setBatch(.double, of: recipe, in: context))
        #expect(try context.fetch(FetchDescriptor<Gathering>()).map(\.halves) == [4])
        // Added after the fifth.
        #expect(app.setNote("Less chile", of: recipe, in: context))
        #expect(try context.fetch(FetchDescriptor<RecipeNote>()).map(\.text) == ["Less chile"])
        // Added after the sixth.
        try app.countCooking(recipe.id, in: context)
        #expect(app.save(context))
        #expect(try context.fetch(FetchDescriptor<CookedRecipe>()).map(\.times) == [1])
    }

    /// The old database is closed when this ends.
    private func save(to file: URL) throws {
        let schema = Schema(versionedSchema: Version1.self)
        let place = ModelConfiguration(schema: schema, url: file, cloudKitDatabase: .none)
        let context = try ModelContext(ModelContainer(for: schema, configurations: place))
        context.insert(Version1.Favorite(recipeID: "rajma-chili"))
        context.insert(Version1.CookingSession(recipeID: "rajma-chili", swipes: "ld", stepCount: 8))
        context.insert(Version1.KitchenTimer(name: "Rice", end: end))
        try context.save()
    }
}
