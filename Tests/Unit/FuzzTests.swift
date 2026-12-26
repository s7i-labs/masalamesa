import Foundation
import SwiftData
import Testing
@testable import MasalaMesa

/// Random steps and awkward values, for what nobody thought to test. The same seed always does the same.
struct FuzzTests {
    @Test(arguments: Fuzz.seeds) func aSavedDayIsTheSameDayEverywhere(seed: UInt64) {
        var fuzz = Fuzz(seed: seed)
        for _ in 0 ..< 200 {
            let day = Day(fuzz.date(), in: fuzz.calendar())
            #expect(Day(day.text) == day)
            let elsewhere = fuzz.calendar()
            #expect(Day(day.date(in: elsewhere), in: elsewhere) == day)
        }
    }

    @Test(arguments: Fuzz.seeds) func whateverIsDoneTheCopyIsRightAndDeletingLeavesNothing(seed: UInt64) throws {
        var fuzz = Fuzz(seed: seed)
        let app = AppModel.sample()
        let context = try app.context()
        for _ in 0 ..< 40 {
            let samples = try context.fetch(FetchDescriptor<Sample>())
            switch fuzz.int(0 ... 4) {
            case 0 where !samples.isEmpty: context.delete(fuzz.pick(samples))
            case 1: app.settings[SampleFeature.isOn] = fuzz.bool()
            case 2: context.rollback()
            default:
                let day = Day(fuzz.date(), in: fuzz.calendar())
                context.insert(Sample(title: fuzz.text().trimmed, dayText: day.text))
            }
            #expect(app.save(context))
        }
        let expected = try context.fetch(FetchDescriptor<Sample>()).map { "\($0.dayText) \($0.title)" }
        let copy = try #require(app.savedCopy())
        #expect(expected.allSatisfy(copy.text.contains))
        #expect(app.deleteEverything())
        #expect(try context.fetchCount(FetchDescriptor<Sample>()) == 0)
        #expect(app.world.settings.allKeys.isEmpty)
    }

    @Test(arguments: Fuzz.seeds) func garbledSettingsNeverStopTheApp(seed: UInt64) {
        var fuzz = Fuzz(seed: seed)
        for _ in 0 ..< 50 {
            let apps: [(AppModel, [any FeatureParts])] = [(.sample(), [SampleFeature()]), (.test(), AllFeatures.list)]
            for (app, features) in apps {
                for setting in features.flatMap(\.settings) {
                    let values: [Any] = [fuzz.text(), fuzz.int(-9 ... 9_999_999), fuzz.bool(), [1.5], Data()]
                    app.world.settings.set(fuzz.pick(values), forKey: SavedSettings.prefix + setting.key)
                }
                app.becameActive()
                #expect(app.savedCopy() != nil)
            }
        }
    }
}
