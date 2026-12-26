import Foundation

/// Random values that are the same every time for the same seed.
nonisolated struct Fuzz: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    /// SplitMix64.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }

    /// The same few every time, so it's quick and never fails by chance. For a longer look, set
    /// TEST_RUNNER_FUZZ_SEED=1000 and TEST_RUNNER_FUZZ_ROUNDS=300 before `kit/lane quick`.
    static let seeds: Range<UInt64> = {
        let settings = ProcessInfo.processInfo.environment
        let first = settings["FUZZ_SEED"].flatMap(UInt64.init) ?? 1
        return first ..< first + (settings["FUZZ_ROUNDS"].flatMap(UInt64.init) ?? 3)
    }()

    mutating func int(_ range: ClosedRange<Int>) -> Int {
        Int.random(in: range, using: &self)
    }

    mutating func bool() -> Bool {
        Bool.random(using: &self)
    }

    mutating func pick<Values: Collection>(_ values: Values) -> Values.Element {
        guard let value = values.randomElement(using: &self) else { preconditionFailure("Nothing to pick from") }
        return value
    }

    /// Clocks that change at midnight, by half an hour or not at all, and both ends of the date line.
    private static let zones = [
        "America/Los_Angeles", "America/Havana", "America/Santiago", "America/Asuncion", "Asia/Beirut", "Africa/Cairo",
        "Atlantic/Azores", "Australia/Lord_Howe", "Pacific/Kiritimati", "Pacific/Pago_Pago", "Pacific/Chatham",
        "Asia/Kathmandu", "Africa/Casablanca", "Europe/London", "UTC",
    ]

    mutating func calendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        guard let zone = TimeZone(identifier: pick(Self.zones)) else { preconditionFailure("Unknown time zone") }
        calendar.timeZone = zone
        return calendar
    }

    /// Mostly near now, and some up to a century away. None before 2012, when Samoa had just skipped a day.
    mutating func date() -> Date {
        let year = 366 * 86400
        return Date(timeIntervalSince1970: Double(1_325_500_000 + int(0 ... (int(1 ... 4) == 1 ? 120 : 20) * year)))
    }

    private static let pieces = [
        "a", "Scan", " ", "  ", "\n", "\r\n", "\r", "\t", "\u{2028}", "\u{85}", "\u{0B}", "\u{0}", "\u{7}", ",", ";",
        "\\", "\\n", ":", "\"", "%", "%@", "%lld", "👩🏽‍⚕️", "🇫🇷", "e\u{301}", "مرحبا", "שלום", "\u{202E}", "\u{200B}",
        "漢字", "../", "/", "-", "0", "٣", "ß", "İ", "ﬁ", "\u{FEFF}", "\u{FFFD}", "\u{1F3FB}",
    ]

    mutating func text() -> String {
        let count = int(1 ... 50) == 1 ? 1200 : int(0 ... 12)
        return (0 ..< count).map { _ in pick(Self.pieces) }.joined()
    }
}
