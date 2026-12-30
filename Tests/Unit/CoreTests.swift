import Foundation
import Testing
@testable import MasalaMesa

struct DayTests {
    @Test func savedTextReadsBack() {
        #expect(Day("2027-03-02")?.text == "2027-03-02")
        #expect(Day("812-1-5")?.text == "0812-01-05")
        for text in ["", "2027", "2027-13-01", "2027-02-40", "soon", "2027-03-02-01"] {
            #expect(Day(text) == nil, "\(text)")
        }
    }

    @Test func aMomentIsADifferentDayElsewhere() throws {
        var there = Calendar(identifier: .buddhist)
        there.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let world = World.isolated()
        #expect(Day(world.now(), in: world.calendar()).text == "2027-03-02")
        #expect(Day(world.now(), in: there).text == "2027-03-03")
        #expect(Day(world.now(), in: world.calendar()).shown(in: world.calendar()) == "Mar 2, 2027")
    }
}

struct LaunchTests {
    @Test func launchOptionsAreRead() {
        let options = LaunchOptions([
            "App", "-screen", "today", "-look", "dark", "-startFresh", "YES", "-flag.timer", "NO", "-other",
        ])
        #expect(options.screen == "today")
        #expect(options.look == "dark")
        #expect(options.startsFresh)
        #expect(options.flags == ["timer": false])
    }

    @Test func debugBuildsHaveUnfinishedFeaturesUnlessTold() {
        let timer = Feature(name: "timer", isReady: false)
        #expect(Flags().isOn(timer))
        #expect(!Flags(overrides: ["timer": false]).isOn(timer))
    }

    /// `kit/lane shots` makes file names of them.
    @Test func everySceneHasItsOwnPlainName() {
        let names = PreviewScene.all.map(\.name)
        #expect(Set(names).count == names.count)
        #expect(names.allSatisfy { $0.wholeMatch(of: /[a-z0-9-]+/) != nil })
    }
}
