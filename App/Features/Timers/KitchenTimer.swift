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
    /// The recipe and step that started it, such as "rajma-chili#4", with "!" after it for a reminder partway. Empty if
    /// a person started it.
    var source: String = ""

    init(name: String, end: Date, source: String = "") {
        self.name = name
        self.end = end
        self.source = source
    }

    /// What they typed, short enough for the Lock Screen, and for iOS, which refuses an alarm of more than 4 KB. One
    /// emoji can take 25 bytes. Nil if that's nothing.
    static func name(_ typed: String) -> String? {
        var name = typed.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(30)
        while name.utf8.count > 200 { name.removeLast() }
        return name.isEmpty ? nil : String(name)
    }

    /// Such as "Flip the quesadillas", while another timer runs on.
    var isReminder: Bool {
        source.hasSuffix("!")
    }

    /// The dish it's for, when timers of others run too: two marinades would look the same.
    @MainActor func dish(among timers: [KitchenTimer]) -> String? {
        let others = timers.contains { $0.recipeID != recipeID }
        return others ? RecipeBook.recipe(recipeID)?.title : nil
    }

    private var recipeID: String {
        String(source.prefix { $0 != "#" })
    }

    /// Such as "Marinade · Paneer Tikka Tacos", or only "Marinade" if it can't be mixed up.
    @MainActor func fullName(among timers: [KitchenTimer]) -> String {
        ([name] + [dish(among: timers)].compactMap(\.self)).joined(separator: " · ")
    }

    /// When a screen has to be drawn again: now, and as each one ends. In order, as SwiftUI wants them.
    static func moments(_ timers: [KitchenTimer], from now: Date) -> [Date] {
        [now] + timers.map(\.end).filter { $0 > now }.sorted()
    }

    /// - Parameter step: its place in the recipe, from 0.
    static func source(_ recipeID: String, step: Int) -> String {
        "\(recipeID)#\(step + 1)"
    }
}
