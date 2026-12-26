// Simulator: these read what only the built and installed app has.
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

    /// Without it iOS refuses alarms and never asks, so timers would be silent on a locked phone.
    @Test func itSaysWhyItAsksForAlarms() {
        let reason = Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String
        #expect(reason?.isEmpty == false)
    }

    @Test func thePrivacyManifestIsInTheApp() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try #require(NSDictionary(contentsOf: url))
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
    }
}
