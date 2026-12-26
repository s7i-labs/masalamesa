import SwiftData
import Testing
@testable import MasalaMesa

struct ItemGroupsTests {
    private func groups(_ days: [String], showsPast: Bool = true) throws -> ItemGroups<String> {
        try ItemGroups(days, today: #require(Day("2027-03-02")), showsPast: showsPast) { Day($0) }
    }

    @Test func todayIsStillComingAndThePastIsNewestFirst() throws {
        let groups = try groups(["2027-02-27", "2027-03-01", "2027-03-02", "2027-03-05"])
        #expect(groups.coming == ["2027-03-02", "2027-03-05"])
        #expect(groups.past == ["2027-03-01", "2027-02-27"])
        #expect(groups.notice == nil)
    }

    @Test func itSaysWhyNothingShows() throws {
        #expect(try groups([]).notice == .empty)
        #expect(try groups(["2027-03-01"], showsPast: false).notice == .onlyPast)
        #expect(try groups(["2027-03-01"]).notice == nil)
    }

    @Test func aDayThatCannotBeReadStillShows() throws {
        #expect(try groups(["?"], showsPast: false).coming == ["?"])
    }

    @Test func anItemNeedsATitle() throws {
        var draft = try ItemDraft(day: #require(Day("2027-03-02")))
        #expect(!draft.canSave)
        draft.title = " \n\u{0}"
        #expect(!draft.canSave)
        draft.title = "Dentist"
        #expect(draft.canSave)
    }
}

struct ItemsFeatureTests {
    @Test func theSavedCopyReadsWell() throws {
        let app = AppModel.test()
        let context = try app.context()
        ItemsFeature().addSample(to: context)
        #expect(app.save(context))
        app.settings[ItemsFeature.showsPast] = false
        let copy = try #require(app.savedCopy())
        #expect(copy.text.contains("2027-03-02 Return library books\n2027-03-04 Dentist"))
        #expect(copy.text.contains("Show past items: Off"))
    }
}
