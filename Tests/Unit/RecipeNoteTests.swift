import SwiftData
import Testing
@testable import MasalaMesa

struct RecipeNoteTests {
    private let app = AppModel.test()

    @Test func aNoteIsKeptChangedAndGoneOnceItIsCleared() throws {
        let context = try app.context()
        let recipe = try #require(RecipeBook.recipe("rajma-chili"))
        func saved() throws -> [String] {
            try context.fetch(FetchDescriptor<RecipeNote>()).map(\.text)
        }
        #expect(app.setNote(" Less chile\n", of: recipe, in: context))
        #expect(try saved() == ["Less chile"])
        #expect(app.setNote("More lime", of: recipe, in: context))
        #expect(try saved() == ["More lime"])
        #expect(app.setNote(" \n", of: recipe, in: context))
        #expect(try saved().isEmpty)
    }

    @Test func finishingTheRecipeKeepsTheNote() throws {
        let context = try app.context()
        let recipe = try #require(RecipeBook.recipe("rajma-chili"))
        #expect(app.setNote("Less chile", of: recipe, in: context))
        #expect(app.startCooking(recipe, in: context))
        let session = try #require(context.fetch(FetchDescriptor<CookingSession>()).first)
        #expect(app.finish(session, in: context))
        #expect(try context.fetchCount(FetchDescriptor<RecipeNote>()) == 1)
    }
}
