import Foundation

// swiftlint:disable english_phrase - the units recipes are written in, which are in English.

/// How someone measures. Recipes are written in cups, ounces and °F, and the rest is worked out from that.
nonisolated enum Units {
    case asWritten, metric

    /// Text in a recipe, such as "Turn the oven on to 375°F" or "salmon fillets, 6 oz each".
    func text(_ written: String) -> String {
        guard self == .metric else { return written }
        return written
            .replacing(/(?:(\d+)\s?°?\s?(-|–|to)\s?)?(\d+)\s?(?:°|degrees)\s?F\b/) { match in
                let low = match.1.flatMap { Int($0) }.map { "\(Self.celsius($0))\(Self.joint(match.2))" } ?? ""
                return "\(low)\(Int(match.3).map(Self.celsius) ?? 0)°C"
            }
            .replacing(Self.measured.ignoresCase()) { match in
                guard let unit = Unit(match.4), let last = Self.number(match.3) else { return String(match.0) }
                guard let first = match.1.flatMap(Self.number) else { return unit.metric(last) }
                return unit.metric(first, last, joint: Self.joint(match.2))
            }
    }

    // swiftlint:disable large_tuple - what Swift calls the parts of an expression

    /// "1½ cups" instead of "1 1/2 cups", which looks like 11/2 from across the counter. Only on the screen: other apps
    /// may not know the sign.
    static func fractions(_ text: String) -> String {
        let signs = [
            "1/2": "½", "1/3": "⅓", "2/3": "⅔", "1/4": "¼", "3/4": "¾", "1/8": "⅛", "3/8": "⅜", "5/8": "⅝", "7/8": "⅞",
            "1/6": "⅙", "5/6": "⅚",
        ]
        return text.replacing(/(?:\b(\d+)[ -])?\b(\d+\/\d+)\b/) { match in
            guard let sign = signs[String(match.2)] else { return String(match.0) }
            // "1-1/2 inches" is one and a half, and not a range.
            return (match.1.map(String.init) ?? "") + sign
        }
    }

    /// For Siri, who would spell out "tbsp".
    static func spoken(_ text: String) -> String {
        let names = [
            "tsp": "teaspoons", "tbsp": "tablespoons", "oz": "ounces", "lb": "pounds", "g": "grams", "kg": "kilograms",
            "ml": "milliliters", "l": "liters", "cm": "centimeters", "mm": "millimeters",
        ]
        return text.replacing(/((?:\d+ )?\d+\/\d+|\d+(?:\.\d+)?) (tsp|tbsp|oz|lb|g|kg|ml|l|cm|mm)\b/) { match in
            let name = names[String(match.2)] ?? String(match.2)
            // "1/2 pound", but "1 1/2 pounds".
            let isOne = match.1 == "1" || match.1.contains("/") && !match.1.contains(" ")
            return "\(match.1) \(isOne ? String(name.dropLast()) : name)"
        }
        .replacing(/\s?\((\d[^)]*)\)/) { ", or \($0.1)," }
    }

    /// Such as "6 oz", "14-oz", "1 1/2 inches", "3-4 pounds" or "9x13-inch".
    private static var measured: Regex<(Substring, Substring?, Substring?, Substring, Substring)> {
        // swiftlint:disable:next line_length - broken up, it would be another expression
        /(?:(\d+[ -]\d+\/\d+|\d+\/\d+|\d+(?:\.\d+)?(?!-\d+\/\d))\s?(-|–|to|x)\s?)?(\d+[ -]\d+\/\d+|\d+\/\d+|\d+(?:\.\d+)?)[ -](fl oz|oz|ounces?|lbs?|pounds?|inch(?:es)?|cups?|quarts?|pints?)\b/
    }

    // swiftlint:enable large_tuple

    /// Here "1-1/2" is one and a half.
    private static func number(_ text: Substring) -> Double? {
        Measure.number(text.replacing("-", with: " ")[...])?.0.value
    }

    private static func joint(_ word: Substring?) -> String {
        word == "to" ? " to " : String(word ?? "-")
    }

    /// An oven's dial goes in tens. What's safe to eat goes up to the next degree, and never down. The rest, such as
    /// warm milk or syrup, is to the degree.
    private static func celsius(_ fahrenheit: Int) -> Int {
        let exact = Double(fahrenheit - 32) / 1.8
        if fahrenheit >= 250, fahrenheit.isMultiple(of: 25) { return Int((exact / 10).rounded()) * 10 }
        return Int((135 ... 170).contains(fahrenheit) ? exact.rounded(.up) : exact.rounded())
    }

    /// Those that metric cooks have no measure for. Spoons are the same everywhere, or nearly.
    enum Unit {
        case cup, quart, pint, fluidOunce, ounce, pound, inch

        init?(_ word: some StringProtocol) {
            switch word.lowercased() {
            case "cup", "cups": self = .cup
            case "qt", "quart", "quarts": self = .quart
            case "pt", "pint", "pints": self = .pint
            case "fl oz": self = .fluidOunce
            case "oz", "ounce", "ounces": self = .ounce
            case "lb", "lbs", "pound", "pounds": self = .pound
            case "inch", "inches": self = .inch
            default: return nil
            }
        }

        /// Such as "340 g". A cup is 240 ml, as on food labels in the US.
        func metric(_ amount: Double) -> String {
            switch self {
            case .cup: Self.rounded(amount * 240, "ml", "l")
            case .quart: Self.rounded(amount * 960, "ml", "l")
            case .pint: Self.rounded(amount * 480, "ml", "l")
            case .fluidOunce: Self.rounded(amount * 30, "ml", "l")
            case .ounce: Self.rounded(amount * 28.35, "g", "kg")
            case .pound: Self.rounded(amount * 453.6, "g", "kg")
            case .inch: amount < 1
                ? "\(Self.short(max(1, (amount * 25.4).rounded()))) mm"
                : "\(Self.short((amount * 2.54 * 2).rounded() / 2)) cm"
            }
        }

        /// "480-720 ml", but "960 ml-1.45 l".
        func metric(_ first: Double, _ last: Double, joint: String) -> String {
            let (low, high) = (metric(first), metric(last))
            let name = high.drop { !$0.isLetter }
            let isSame = low.drop { !$0.isLetter } == name
            return "\(isSame ? String(low.dropLast(name.count + 1)) : low)\(joint)\(high)"
        }

        /// To what a scale or a jug shows, and never to nothing.
        private static func rounded(_ amount: Double, _ small: String, _ large: String) -> String {
            let step = amount < 20 ? 1.0 : amount < 100 ? 5 : amount < 995 ? 10 : 50
            let near = max(1, (amount / step).rounded() * step)
            return near < 1000 ? "\(short(near)) \(small)" : "\(short(near / 1000)) \(large)"
        }

        /// 2.5, but 2 and not 2.0.
        private static func short(_ value: Double) -> String {
            value == value.rounded() ? "\(Int(value))" : "\((value * 100).rounded() / 100)"
        }
    }
}

nonisolated extension Recipe.Ready {
    /// Up to the next degree: the FDA's temperature is the least that's safe.
    var celsius: Int {
        Int((Double(fahrenheit - 32) / 1.8).rounded(.up))
    }
}

nonisolated extension Recipe.Step {
    func shown(in units: Units) -> Recipe.Step {
        Recipe.Step(
            text: units.text(text), uses: uses, timer: timer, ready: ready, after: after,
            reminder: reminder.map(units.text)
        )
    }
}

// swiftlint:enable english_phrase
