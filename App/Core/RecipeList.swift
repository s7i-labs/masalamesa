import CryptoKit
import Foundation

/// The recipes on the website, all in one file. A recipe this version can't fully understand is left out: shown without
/// an allergen it doesn't know, it could hurt someone.
nonisolated struct RecipeList {
    let recipes: [Recipe]
    /// How many were left out.
    let leftOut: Int

    /// Fails if there isn't a single good one, so that the app keeps those it has.
    init(_ data: Data) throws {
        let entries = try JSONDecoder().decode(File.self, from: data).recipes
        var ids: Set<String> = []
        recipes = entries.compactMap(\.recipe).filter { $0.problems.isEmpty && ids.insert($0.id).inserted }
            .sorted { $0.title < $1.title }
        leftOut = entries.count - recipes.count
        if recipes.isEmpty { throw CocoaError(.coderInvalidValue) }
    }

    /// As the website writes it beside the file: one for all the recipes, and the same for everyone.
    static func hash(of file: Data) -> String {
        SHA256.hash(data: file).map { String(format: "%02x", $0) }.joined()
    }

    private struct File: Decodable {
        let recipes: [Entry]
    }

    private struct Entry: Decodable {
        let recipe: Recipe?

        init(from decoder: any Decoder) {
            do { recipe = try Recipe(from: decoder) } catch { recipe = nil }
        }
    }
}
