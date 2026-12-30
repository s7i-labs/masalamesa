// Simulator: these read what only the built and installed app has.
import AlarmKit
import Foundation
import Testing
@testable import MasalaMesa

struct BuiltAppTests {
    @Test func theNameIsRightEverywhere() {
        let name = #"Masala Mesa"#
        #expect(Bundle.main.infoDictionary?["CFBundleName"] as? String == name)
        #expect(Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String == name)
        #expect(AppInfo.name == name)
        #expect(!AppInfo.version.contains("?"))
    }

    /// WCAG 1.3.4: someone's phone may be fixed in a holder, either way up.
    @Test func everyScreenCanBeTurned() throws {
        let key = "UISupportedInterfaceOrientations"
        let ways = try #require(Bundle.main.object(forInfoDictionaryKey: key) as? [String])
        for way in ["Portrait", "LandscapeLeft", "LandscapeRight"] {
            #expect(ways.contains("UIInterfaceOrientation\(way)"))
        }
    }

    /// Without it iOS refuses alarms and never asks, so timers would be silent on a locked phone.
    @Test func itSaysWhyItAsksForAlarms() {
        let reason = Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String
        #expect(reason?.isEmpty == false)
    }

    /// Without it iOS has nothing to draw a countdown with, and may end the alarm.
    @Test func theTimerWidgetIsInTheApp() throws {
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSSupportsLiveActivities") as? Bool == true)
        let plugIns = try #require(Bundle.main.builtInPlugInsURL)
        let widget = try #require(Bundle(url: plugIns.appending(path: "TimerWidget.appex")))
        #expect(widget.bundleIdentifier == "dev.s7i.masalamesa.timers")
        // Apple refuses an upload in which these differ.
        for key in ["CFBundleVersion", "CFBundleShortVersionString"] {
            #expect(widget.infoDictionary?[key] as? String == Bundle.main.infoDictionary?[key] as? String)
        }
    }

    /// iOS refuses more than 4 KB. A real phone's paths are longer than these, so some room is left.
    @Test func aCountdownIsSmallEnoughForIOS() throws {
        let long = String(repeating: "Ñandú ", count: 100)
        for (isPlain, most) in [(true, 3000), (false, 3500)] {
            let sent = try JSONEncoder().encode(SystemAlarms.attributes(name: long, countsDown: true, isPlain: isPlain))
            #expect(sent.count < most)
            // iOS reads the button's words outside the app.
            let read = try JSONDecoder().decode(AlarmAttributes<TimerAlarm>.self, from: sent)
            let button = read.presentation.alert.secondaryButton.map { String(localized: $0.text) }
            #expect(button == (isPlain ? nil : "+1 min"))
        }
    }

    @Test func thePrivacyManifestIsInTheApp() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try #require(NSDictionary(contentsOf: url))
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
    }
}
