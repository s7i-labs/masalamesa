import SwiftData

/// After a release, never rename or remove a property, or change what its values mean. New ones need a default.
@Model
final class Item {
    var title: String = ""
    /// A `Day` as text, so that it's the same day in every time zone.
    var dayText: String = ""

    init(title: String, day: Day) {
        self.title = title
        dayText = day.text
    }

    var day: Day? {
        Day(dayText)
    }
}
