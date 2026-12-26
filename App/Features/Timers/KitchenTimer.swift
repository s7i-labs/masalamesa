import Foundation
import SwiftData

/// A timer that's running, or done and not yet put away.
/// After a release, never rename or remove a property, or change what its values mean. New ones need a default.
@Model
final class KitchenTimer {
    /// Also the alarm's in iOS. A timer that gets a new end gets a new one.
    var alarmID: UUID = UUID()
    var name: String = ""
    var end: Date = Date.distantPast
    /// The recipe and swipe that started it, so that undoing the swipe stops it. Empty if a person started it.
    var source: String = ""

    init(name: String, end: Date, source: String = "") {
        self.name = name
        self.end = end
        self.source = source
    }
}
