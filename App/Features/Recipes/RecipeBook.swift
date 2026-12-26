import Foundation

/// The recipes that come with the app, from the files in Book.
nonisolated enum RecipeBook {
    /// Read once. In alphabetical order, so that a recipe is always where it was.
    static let shared = read()

    static var recipes: [Recipe] {
        shared.recipes
    }

    static func recipe(_ id: String) -> Recipe? {
        recipes.first { $0.id == id }
    }

    /// A file that can't be read is left out, and the tests stop it from getting this far.
    private static func read() -> (recipes: [Recipe], problems: [any Error]) {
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
