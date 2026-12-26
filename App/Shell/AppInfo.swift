import Foundation

/// The addresses in the app, written down only here.
enum AppInfo {
    static let privacyPolicy = URL(string: "https://masalamesa.s7i.dev/privacy")
    static let supportEmail = "admin@s7i.dev"

    static var name: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "MasalaMesa"
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let parts = ["CFBundleShortVersionString", "CFBundleVersion"].map { info?[$0] as? String ?? "?" }
        return "\(parts[0]) (\(parts[1]))"
    }
}
