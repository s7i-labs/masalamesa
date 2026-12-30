import Foundation

// swiftlint:disable english_phrase - the words recipes are written in, which are in English.

/// How much of a recipe someone makes.
nonisolated enum Batch: Int, CaseIterable {
    /// Saved as how many halves it is. Never change these after a release.
    case half = 1, whole = 2, more = 3, double = 4, triple = 6

    /// Such as 12 people for a recipe for 6 that's doubled.
    func serves(_ people: Int) -> Int {
        people * rawValue / 2
    }

    /// Half of a recipe for 5, or one and a half, would serve nobody in particular.
    static func choices(serves people: Int) -> [Batch] {
        people.isMultiple(of: 2) ? allCases : [.whole, .double, .triple]
    }
}

nonisolated extension Recipe {
    /// What's still to get, one on each line.
    func shoppingList(_ batch: Batch, _ units: Units, without names: Set<String>) -> [String] {
        ingredients.filter { !names.contains($0.name) }.map { $0.scaled(batch, units) }
            .map { "\($0.amount) \($0.name)" }
    }
}

nonisolated extension Recipe.Ingredient {
    /// The amount in a smaller or larger batch, and the name to go with it: 1 onion, but 2 onions.
    func scaled(_ batch: Batch, _ units: Units) -> Recipe.Ingredient {
        guard batch != .whole || units != .asWritten else { return self }
        let measure = Measure(amount)
        let new = batch == .whole ? nil : measure?.scaled(batch)
        // Without a unit, the amount counts the ingredient itself.
        let newName = if let new, measure?.hasUnit == false { Nouns.name(name, isMany: new.isMany) } else { name }
        let metric = units == .metric ? measure?.metric(batch) : nil
        return Recipe.Ingredient(
            amount: metric ?? units.text(new?.text ?? amount), name: units.text(newName), contains: contains
        )
    }
}

/// An amount as it's written in a recipe, such as "3 cups (12 oz)", "2-3" or "2 14-oz cans".
nonisolated struct Measure {
    private let text: String
    private let first: Fraction
    /// The end of a range, such as the 3 in "2-3".
    private let second: (joint: String, value: Fraction)?
    private let rest: String

    /// Left as they are in any batch.
    static let unmeasured = ["to taste", "as needed", "a pinch", "for "]

    /// Nil if it doesn't start with a number that the app can read.
    init?(_ text: String) {
        guard let (first, end) = Self.number(text[...]) else { return nil }
        self.text = text
        self.first = first
        let rest = text[end...]
        let joint = rest.prefixMatch(of: /\s*(?:-|–|to\s)\s*/)
        if let joint, let (value, end) = Self.number(rest[joint.range.upperBound...]) {
            second = (String(joint.output), value)
            self.rest = String(text[end...])
        } else {
            second = nil
            self.rest = String(rest)
        }
    }

    /// Whoever adds a recipe hears about one the app would get wrong.
    static func canScale(_ text: String) -> Bool {
        if unmeasured.contains(where: text.lowercased().hasPrefix) { return true }
        return text.allSatisfy { $0.isASCII || $0 == "–" || $0.isLetter } && Measure(text)?.isClear == true
    }

    /// Not "2 6-oz", where the size of each would change too, "1-1/2", which is no range, or "1,000".
    private var isClear: Bool {
        if let second, second.value < first { return false }
        let others = rest.replacing(/\(.*?\)|(?:\+|plus)\s*\d[\d\s\/.]*/, with: "")
        let hasSize = rest.contains(/\d/) && rest.contains("inch")
        return isPacked || !(hasSize || others.contains(/\d/))
    }

    var hasUnit: Bool {
        words.contains { Self.measures.contains($0) || Nouns.units[$0] != nil || Nouns.units.values.contains($0) }
    }

    func scaled(_ batch: Batch) -> (text: String, isMany: Bool) {
        let factor = Fraction(batch.rawValue, 2)
        let last = (second?.value ?? first) * factor
        let isMany = last > Fraction(1, 1)
        let tail = Nouns.units(in: isPacked ? rest : scaledNumbers(in: rest, by: factor), isMany: isMany)
        if let second { return ("\(first * factor)\(second.joint)\(last)\(tail)", isMany) }
        return (Self.spoons(last, tail) ?? "\(last)\(tail)", isMany)
    }

    /// Worked out from the exact amount, so that half of 1/3 cup is 40 ml, and no spoons. By weight where the recipe
    /// says it: "3 cups (12 oz)" is 340 g. Nil if it's in nothing that metric cooks don't have.
    func metric(_ batch: Batch) -> String? {
        guard !isPacked, let start = rest.prefixMatch(of: /[\s-]*([a-z]+(?: oz)?)\b/),
              let unit = Units.Unit(start.1) else { return nil }
        let factor = Fraction(batch.rawValue, 2)
        let after = rest[start.range.upperBound...]
        let weight = after.prefixMatch(of: /\s*\(([\d\s\/.]+?)\s*(oz|lb)\)/)
        if let weight, let (value, _) = Self.number(weight.1), let unit = Units.Unit(weight.2) {
            return unit.metric((value * factor).value) + after[weight.range.upperBound...]
        }
        let tail = Units.metric.text(scaledNumbers(in: String(after), by: factor))
        guard let second else { return unit.metric((first * factor).value) + tail }
        return unit.metric((first * factor).value, (second.value * factor).value, joint: second.joint) + tail
    }

    /// The size of a can stays the same: half of "2 cans (15 oz)" is "1 can (15 oz)".
    private var isPacked: Bool {
        !Set(words).isDisjoint(with: ["can", "cans", "jar", "jars", "package", "packages", "packet", "packets", "bag",
                                      "bags", "box", "boxes", "bottle", "bottles", "tin", "tins", "each"])
    }

    private var words: [String] {
        rest.lowercased().split { !$0.isLetter }.map(String.init)
    }

    /// The same for one and for many.
    private static let measures: Set<String> = ["tsp", "tbsp", "oz", "lb", "lbs", "g", "kg", "ml", "l", "qt", "pt"]

    /// Such as the "12" in "3 cups (12 oz)".
    private func scaledNumbers(in text: String, by factor: Fraction) -> String {
        var (left, done) = (text[...], "")
        while let start = left.firstIndex(where: { $0.isASCII && $0.isNumber }) {
            done += left[..<start]
            guard let (value, end) = Self.number(left[start...]) else { break }
            done += "\(value * factor)"
            left = left[end...]
        }
        return done + left
    }

    /// "1 1/2", "1/2", "2" or "1.5", and where it ends.
    static func number(_ text: Substring) -> (Fraction, String.Index)? {
        if let match = text.prefixMatch(of: /(?:(\d{1,4})\s+)?(\d{1,4})\/(\d{1,4})/) {
            guard let top = Int(match.2), let bottom = Int(match.3), bottom > 0 else { return nil }
            let whole = match.1.flatMap { Int($0) } ?? 0
            return (Fraction(whole * bottom + top, bottom), match.range.upperBound)
        }
        if let match = text.prefixMatch(of: /(\d{1,4})\.(\d{1,2})/) {
            guard let whole = Int(match.1), let part = Int(match.2) else { return nil }
            let bottom = match.2.count == 1 ? 10 : 100
            return (Fraction(whole * bottom + part, bottom), match.range.upperBound)
        }
        guard let match = text.prefixMatch(of: /\d{1,5}/), let whole = Int(match.output) else { return nil }
        return (Fraction(whole, 1), match.range.upperBound)
    }

    /// In spoons, if there's no such cup or spoon: half of 1/3 cup is 2 tbsp + 2 tsp. Nil if it's fine as it is.
    private static func spoons(_ value: Fraction, _ tail: String) -> String? {
        guard let unit = tail.prefixMatch(of: /\s*(cups?|tbsp|tsp|g|ml)\b/) else { return nil }
        let after = tail[unit.range.upperBound...]
        switch unit.1 {
        case "cup", "cups":
            let part = value.part
            let cups = [Fraction(0, 1), Fraction(1, 4), Fraction(1, 3), Fraction(1, 2), Fraction(2, 3), Fraction(3, 4)]
            guard !cups.contains(part), let cup = cups.last(where: { $0 < part }) else { return nil }
            let whole = Fraction(value.whole, 1) + cup
            let most = whole == Fraction(0, 1) ? [] : ["\(whole) \(whole > Fraction(1, 1) ? "cups" : "cup")"]
            return (most + spoons((part - cup) * Fraction(48, 1))).joined(separator: " + ") + after
        case "tbsp":
            guard value.part != Fraction(0, 1) else { return nil }
            return spoons(value * Fraction(3, 1)).joined(separator: " + ") + after
        case "tsp":
            if value < Fraction(1, 8) { return "a pinch" + after }
            // Nobody wants to count to six: it's 2 tbsp.
            if !(value < Fraction(3, 1)) { return spoons(value).joined(separator: " + ") + after }
            // One and a half times 1/4 tsp is 3/8, and there's no such spoon.
            let eighth = Fraction(1, 8)
            guard value > eighth, value.part * Fraction(8, 1) == Fraction((value.part * Fraction(8, 1)).whole, 1),
                  !(value.part * Fraction(8, 1)).isEven else { return nil }
            return "\(value - eighth) tsp + 1/8 tsp" + after
        default:
            // No scale at home shows half a gram.
            return value.part == Fraction(0, 1) ? nil : "\(Fraction(value.whole + 1, 1))\(tail)"
        }
    }

    private static func spoons(_ tsp: Fraction) -> [String] {
        let tbsp = tsp.whole / 3
        let left = tsp - Fraction(tbsp * 3, 1)
        return (tbsp > 0 ? ["\(tbsp) tbsp"] : []) + (left > Fraction(0, 1) ? ["\(left) tsp"] : [])
    }
}

/// Kept exact, as half of 1/3 is no round number. It reads as cooks write it: "1 1/2".
nonisolated struct Fraction: Equatable, Comparable, CustomStringConvertible {
    private let top: Int
    private let bottom: Int

    init(_ top: Int, _ bottom: Int) {
        var (common, left) = (abs(top), bottom)
        while left != 0 { (common, left) = (left, common % left) }
        self.top = top / max(common, 1)
        self.bottom = bottom / max(common, 1)
    }

    var whole: Int {
        top / bottom
    }

    var value: Double {
        Double(top) / Double(bottom)
    }

    /// Of whole numbers.
    var isEven: Bool {
        whole.isMultiple(of: 2)
    }

    var part: Fraction {
        self - Fraction(whole, 1)
    }

    var description: String {
        let left = top % bottom
        if left == 0 { return "\(whole)" }
        return whole == 0 ? "\(left)/\(bottom)" : "\(whole) \(left)/\(bottom)"
    }

    static func < (one: Fraction, other: Fraction) -> Bool {
        one.top * other.bottom < other.top * one.bottom
    }

    static func * (one: Fraction, other: Fraction) -> Fraction {
        Fraction(one.top * other.top, one.bottom * other.bottom)
    }

    static func + (one: Fraction, other: Fraction) -> Fraction {
        Fraction(one.top * other.bottom + other.top * one.bottom, one.bottom * other.bottom)
    }

    static func - (one: Fraction, other: Fraction) -> Fraction {
        one + Fraction(-other.top, other.bottom)
    }
}

/// One onion, two onions. Recipes are in English.
nonisolated enum Nouns {
    /// Units that change with how many there are.
    static let units = [
        "cup": "cups", "can": "cans", "jar": "jars", "package": "packages", "packet": "packets", "bag": "bags",
        "box": "boxes", "bottle": "bottles", "tin": "tins", "clove": "cloves", "slice": "slices", "stick": "sticks",
        "sprig": "sprigs", "piece": "pieces", "head": "heads", "stalk": "stalks", "bunch": "bunches", "ear": "ears",
        "handful": "handfuls", "pound": "pounds", "ounce": "ounces", "inch": "inches", "quart": "quarts",
        "teaspoon": "teaspoons", "tablespoon": "tablespoons", "gram": "grams", "strip": "strips",
    ]
    private static let one = Dictionary(uniqueKeysWithValues: units.map { ($1, $0) })
    /// Those that don't follow the rules below.
    private static let odd = [
        "leaf": "leaves", "loaf": "loaves", "half": "halves", "potato": "potatoes", "tomato": "tomatoes",
        "mango": "mangoes", "chile": "chiles", "cookie": "cookies", "radish": "radishes", "squash": "squashes",
        "peach": "peaches", "sandwich": "sandwiches",
    ]
    private static let oddOne = Dictionary(uniqueKeysWithValues: odd.map { ($1, $0) })

    static func units(in text: String, isMany: Bool) -> String {
        text.replacing(/[a-z]+/) { match in
            let word = String(match.output)
            return (isMany ? units[word] : one[word]) ?? word
        }
    }

    /// Changes the thing itself: "chipotle in adobo" becomes "chipotles in adobo".
    static func name(_ name: String, isMany: Bool) -> String {
        let end = name.firstMatch(of: /,| \(| (?:in|of|with|for|from|on|to|without|cut)\b/)?.range.lowerBound
            ?? name.endIndex
        let start = name[..<end].lastIndex(of: " ").map(name.index(after:)) ?? name.startIndex
        let noun = String(name[start ..< end])
        return name[..<start] + (isMany ? many(noun) : single(noun)) + name[end...]
    }

    private static func many(_ noun: String) -> String {
        if let many = odd[noun] { return many }
        if noun.hasSuffix("s") { return noun }
        if noun.hasSuffix("y"), let before = noun.dropLast().last, !"aeiou".contains(before) {
            return noun.dropLast() + "ies"
        }
        return ["x", "z", "ch", "sh"].contains(where: noun.hasSuffix) ? noun + "es" : noun + "s"
    }

    private static func single(_ noun: String) -> String {
        if let single = oddOne[noun] { return single }
        if noun.hasSuffix("ies") { return noun.dropLast(3) + "y" }
        if ["xes", "ches", "shes"].contains(where: noun.hasSuffix) { return String(noun.dropLast(2)) }
        return noun.hasSuffix("s") && !noun.hasSuffix("ss") ? String(noun.dropLast()) : noun
    }
}

// swiftlint:enable english_phrase
