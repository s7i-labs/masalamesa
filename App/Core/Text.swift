import Foundation

nonisolated extension String {
    /// Also without null characters, which can be pasted. Saved text ends at the first one, and the rest would be lost.
    var trimmed: String {
        replacing("\u{0}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
