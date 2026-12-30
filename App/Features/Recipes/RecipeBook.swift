import Foundation
import Observation
import SwiftData
import SwiftUI

/// The recipes: those from the website once they're downloaded, and until then those that come with the app.
@Observable
final class RecipeBook {
    static let current = RecipeBook()
    /// From the files in Book. A file that can't be read is left out, and the tests stop it from getting this far.
    nonisolated static let bundled = readBundle()

    /// In alphabetical order.
    private(set) var recipes = bundled.recipes
    @ObservationIgnored private var running: Task<Result, Never>?
    /// When the website last answered. Not saved, so every launch looks again.
    @ObservationIgnored private var checkedAt: Date?
    /// Nil if there's no copy on the device, or one that can't be read.
    @ObservationIgnored private var copyHash: String?

    static var recipes: [Recipe] {
        current.recipes
    }

    static func recipe(_ id: String) -> Recipe? {
        recipes.first { $0.id == id }
    }

    /// The ones this version of the app downloaded before. An update of the app brings newer ones, so it starts over.
    func open(_ app: AppModel) {
        do {
            guard let data = try app.world.recipes.saved() else { return }
            recipes = try RecipeList(data).recipes
            copyHash = RecipeList.hash(of: data)
        } catch {
            app.world.record(.failed(.readRecipes, error))
        }
    }

    /// What came of looking for new ones.
    enum Result {
        case new, same
        /// There are new ones, but the dish they're cooking changed.
        case waits
        /// No connection, or a file that's no good. Everything stays as it is.
        case failed
    }

    /// At every launch, and when someone comes back a minute or more after the last time.
    func update(_ app: AppModel) async {
        if let checkedAt, abs(app.world.now().timeIntervalSince(checkedAt)) < 60 { return }
        if running == nil { _ = await look(app, isAsked: false) }
    }

    /// Someone asked for it, so it looks again whenever that was.
    func refresh(_ app: AppModel) async -> Result {
        _ = await running?.value
        return await look(app, isAsked: true)
    }

    /// Goes on if the screen that asked is gone.
    private func look(_ app: AppModel, isAsked: Bool) async -> Result {
        let task = Task {
            let result = await compare(app, isAsked: isAsked)
            running = nil
            return result
        }
        running = task
        return await task.value
    }

    /// Only a hash, and the recipes if it's a new one.
    private func compare(_ app: AppModel, isAsked: Bool) async -> Result {
        let now = app.world.now()
        do {
            if try await app.world.recipes.hash(isAsked: isAsked) == copyHash {
                checkedAt = now
                return .same
            }
            let data = try await app.world.recipes.download(isAsked: isAsked)
            let list = try RecipeList(data)
            guard !changesADishInProgress(list, app) else { return .waits }
            try app.world.recipes.save(data)
            checkedAt = now
            copyHash = RecipeList.hash(of: data)
            app.world.record(.recipesDownloaded(count: list.recipes.count, leftOut: list.leftOut))
            // The first download can be what came with the app.
            guard recipes != list.recipes else { return .same }
            recipes = list.recipes
            return .new
        } catch {
            app.world.record(.failed(.downloadRecipes, error))
            return .failed
        }
    }

    /// A recipe mustn't change under someone's hands, so all of them wait. One they left a day ago can.
    /// One that's missing, as an update of the app removes the downloaded ones, has to come back.
    private func changesADishInProgress(_ list: RecipeList, _ app: AppModel) -> Bool {
        guard let context = app.store?.mainContext else { return false }
        do {
            let sessions = try context.fetch(FetchDescriptor<CookingSession>())
            let cooking = Set(sessions.filter { !$0.isOld(now: app.world.now()) }.map(\.recipeID))
            return recipes.contains { cooking.contains($0.id) && !list.recipes.contains($0) }
        } catch {
            app.world.record(.failed(.readRecipes, error))
            return true
        }
    }

    private nonisolated static func readBundle() -> (recipes: [Recipe], problems: [any Error]) {
        let files = Bundle(for: AppModel.self).urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        var recipes: [Recipe] = []
        var problems: [any Error] = []
        for file in files {
            do {
                try recipes.append(JSONDecoder().decode(Recipe.self, from: Data(contentsOf: file)))
            } catch {
                problems.append(error)
            }
        }
        return (recipes.sorted { $0.title < $1.title }, problems)
    }
}

/// Looks for new recipes whenever the app comes to the front.
struct RecipeUpdates: View {
    let content: AnyView
    let app: AppModel
    @Environment(\.scenePhase) private var phase

    var body: some View {
        content.task(id: phase) {
            if phase == .active, LaunchOptions.current.downloads { await RecipeBook.current.update(app) }
        }
    }
}
