import Foundation
import Testing
@testable import MasalaMesa

struct RecipeUpdateTests {
    private let recorder = Recorder()
    private let app: AppModel
    private let source: PretendRecipes
    private let book = RecipeBook()

    init() throws {
        app = .test(recorder)
        source = try #require(app.world.recipes as? PretendRecipes)
    }

    /// A recipe with nothing wrong, unless a test puts something in.
    private nonisolated static func recipe(
        _ id: String = "chai", steps: String = #"{"text": "Boil the tea.", "uses": ["tea"]}"#,
        contains: String = "[]", serves: Int = 2, look: String = "chile", name: String = "tea"
    ) -> String {
        """
        {"id": "\(id)", "title": "\(id)", "summary": "Hot", "sample": false, "look": "\(look)", "serves": \(serves),
        "minutes": 10, "ingredients": [{"amount": "2 cups", "name": "\(name)", "contains": \(contains)}],
        "prep": [], "cook": [\(steps)]}
        """
    }

    private nonisolated static let noTime =
        #"{"name": "Tea", "minutes": 0, "checks": [{"name": "Rest", "minutes": 1}]}"#

    private nonisolated static func file(_ recipes: String...) -> Data {
        Data(#"{"recipes": [\#(recipes.joined(separator: ","))]}"#.utf8)
    }

    @Test func newRecipesTakeThePlaceOfTheOnesInTheApp() async {
        #expect(book.recipes == RecipeBook.bundled.recipes)
        source.website = Self.file(Self.recipe("lassi"), Self.recipe("chai"))
        await book.update(app)
        #expect(book.recipes.map(\.id) == ["chai", "lassi"])
        #expect(recorder.events.contains(.recipesDownloaded(count: 2, leftOut: 0)))
        // And they're there at the next launch, without a connection.
        let next = RecipeBook()
        next.open(app)
        #expect(next.recipes == book.recipes)
    }

    @Test(arguments: [nil, Data(), Data("<html>".utf8), file(), file("{}")])
    func withoutAGoodFileNothingChanges(_ website: Data?) async {
        source.website = website
        await book.update(app)
        #expect(book.recipes == RecipeBook.bundled.recipes)
        #expect(source.copy == nil)
    }

    @Test func aCopyThatBrokeIsIgnored() {
        source.copy = Data("{".utf8)
        book.open(app)
        #expect(book.recipes == RecipeBook.bundled.recipes)
    }

    @Test func everyLaunchLooksForNewOnes() async {
        source.website = Self.file(Self.recipe("chai"))
        await book.update(app)
        source.website = Self.file(Self.recipe("chai"), Self.recipe("lassi"))
        // Back in the app a moment later, it doesn't ask again.
        await book.update(app)
        #expect(source.timesAsked == 1)
        let next = RecipeBook()
        next.open(app)
        await next.update(app)
        #expect(next.recipes.map(\.id) == ["chai", "lassi"])
    }

    @Test(arguments: [(0.9, 1), (1.1, 2)])
    func comingBackLooksAgainAfterAWhile(_ minutes: Double, _ times: Int) async {
        source.website = Self.file(Self.recipe())
        await book.update(app)
        var world = app.world
        let later = world.now().addingTimeInterval(minutes * 60)
        world.now = { later }
        await book.update(AppModel(world: world))
        #expect(source.timesAsked == times)
    }

    @Test func theSameRecipesAreNotDownloadedAgain() async {
        source.website = Self.file(Self.recipe())
        await book.update(app)
        let next = RecipeBook()
        next.open(app)
        await next.update(app)
        #expect(source.timesAsked == 2 && source.timesDownloaded == 1)
    }

    @Test func aCopyThatBrokeIsDownloadedAgain() async {
        source.website = Data("{".utf8)
        source.copy = source.website
        book.open(app)
        await book.update(app)
        #expect(source.timesDownloaded == 1)
    }

    /// As `shasum -a 256` says it, and `kit/site`.
    @Test func theHashIsTheWebsites() {
        #expect(RecipeList.hash(of: Data("chai\n".utf8))
            == "25495008562bddec415a0f415996f47942cd30e4d2ac9ae904e01c2fe470d161")
    }

    @Test func askingLooksRightAwayAndSaysWhatCameOfIt() async throws {
        #expect(await book.refresh(app) == .failed)
        source.website = Self.file(Self.recipe("chai"))
        #expect(await book.refresh(app) == .new)
        #expect(await book.refresh(app) == .same)
        #expect(source.timesAsked == 3)
        try app.context().insert(CookingSession(recipeID: "chai", stepCount: 1, startedAt: app.world.now()))
        source.website = Self.file(Self.recipe("chai", serves: 4))
        #expect(await book.refresh(app) == .waits)
        #expect(book.recipes.map(\.serves) == [2])
    }

    @Test func withoutAConnectionTheNextTimeAsksAgain() async {
        await book.update(app)
        source.website = Self.file(Self.recipe())
        await book.update(app)
        #expect(book.recipes.map(\.id) == ["chai"])
    }

    /// Another number of steps would send them back to the first.
    @Test func aRecipeDoesNotChangeWhileSomeoneCooks() async throws {
        let context = try app.context()
        source.website = Self.file(Self.recipe())
        source.meanwhile = { [app] in
            context.insert(CookingSession(recipeID: "rajma-chili", stepCount: 1, startedAt: app.world.now()))
        }
        await book.update(app)
        #expect(source.timesDownloaded == 1)
        #expect(source.copy == nil)
        #expect(book.recipes == RecipeBook.bundled.recipes)
    }

    /// A half-cooked dish they walked away from would keep every new recipe out for a day.
    @Test func newOnesArriveWhileADishIsOn() async throws {
        source.website = Self.file(Self.recipe("chai"))
        await book.update(app)
        try app.context().insert(CookingSession(recipeID: "chai", stepCount: 1, startedAt: app.world.now()))
        source.website = Self.file(Self.recipe("chai"), Self.recipe("lassi"))
        let next = RecipeBook()
        next.open(app)
        await next.update(app)
        #expect(next.recipes.map(\.id) == ["chai", "lassi"])
    }

    /// The app was updated while they cooked one that isn't built in. Waiting would keep their dish off the screen.
    @Test func aDishThatIsMissingComesBack() async throws {
        try app.context().insert(CookingSession(recipeID: "chai", stepCount: 1, startedAt: app.world.now()))
        source.website = Self.file(Self.recipe())
        await book.update(app)
        #expect(book.recipes.map(\.id) == ["chai"])
    }

    @Test func oneLeftADayAgoDoesNotStopIt() async throws {
        let twoDaysAgo = app.world.now().addingTimeInterval(-48 * 3600)
        try app.context().insert(CookingSession(recipeID: "chai", stepCount: 1, startedAt: twoDaysAgo))
        source.website = Self.file(Self.recipe())
        await book.update(app)
        #expect(book.recipes.map(\.id) == ["chai"])
    }

    /// The app may be older than the recipe. It can't warn about what it doesn't know, or trust any number.
    @Test(arguments: [
        recipe("bad", contains: #"["mustard"]"#), recipe("bad", look: "tamale"), recipe("../bad"), recipe("good"),
        recipe("bad", serves: 0), recipe("bad", name: "cheddar"), #"{"id": "bad"}"#, "7",
        recipe("bad", steps: #"{"text": "Boil.", "uses": ["milk"]}"#), recipe("bad", serves: -1),
        recipe("bad", steps: #"{"text": "Boil.", "uses": ["tea"], "timer": \#(noTime)}"#),
        recipe("bad", steps: #"{"text": "Boil.", "uses": ["tea"], "timer": {"name": "Tea", "minutes": \#(Int.max)}}"#),
        recipe("bad", steps: #"{"text": "Boil.", "uses": ["tea"], "after": ["Rice"]}"#),
    ])
    func aRecipeItCannotTrustIsLeftOut(_ bad: String) throws {
        let list = try RecipeList(Self.file(Self.recipe("good"), bad))
        #expect(list.recipes.map(\.id) == ["good"])
        #expect(list.leftOut == 1)
    }

    @Test func theCopyBelongsToOneVersionOfTheApp() throws {
        let folder = try TestFolder()
        let old = WebsiteRecipes(folder: folder.url, version: "1.0 (2)")
        let new = WebsiteRecipes(folder: folder.url, version: "1.0 (3)")
        #expect(try old.saved() == nil)
        try old.save(Data("old".utf8))
        #expect(try old.saved() == Data("old".utf8))
        #expect(try new.saved() == nil)
        try new.save(Data("new".utf8))
        #expect(try folder.files == ["1.0 (3).json"])
    }
}
