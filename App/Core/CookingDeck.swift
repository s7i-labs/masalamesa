/// What someone did with a card. The letters are saved: never change them after a release.
nonisolated enum Swipe: Character {
    case done = "d"
    case later = "l"
}

/// The steps of a recipe as a stack of cards. It's worked out from the swipes so far, so only those are saved, and
/// undoing is leaving out the last one.
nonisolated struct CookingDeck: Equatable {
    let prepCount: Int
    let total: Int
    private(set) var swipes: [Swipe] = []
    /// The steps still to do, by their place in the recipe. The first is the card on top.
    private(set) var waiting: [Int]

    init(prep: Int, cook: Int, saved: String = "") {
        prepCount = prep
        total = prep + cook
        waiting = Array(0 ..< prep + cook)
        saved.compactMap(Swipe.init).forEach { swipe($0) }
    }

    var current: Int? {
        waiting.first
    }

    var doneCount: Int {
        total - waiting.count
    }

    /// Prep can be done in any order. Cooking can't, so those cards only go one way.
    var canPutOff: Bool {
        waiting.count(where: { $0 < prepCount }) > 1
    }

    var saved: String {
        String(swipes.map(\.rawValue))
    }

    /// Does nothing if the card can't go that way.
    mutating func swipe(_ swipe: Swipe) {
        guard let card = current, swipe == .done || canPutOff else { return }
        waiting.removeFirst()
        if swipe == .later {
            // Behind the rest of the prep, and still before the cooking.
            waiting.insert(card, at: waiting.count(where: { $0 < prepCount }))
        }
        swipes.append(swipe)
    }

    mutating func undo() {
        self = CookingDeck(prep: prepCount, cook: total - prepCount, saved: String(saved.dropLast()))
    }
}

/// Whether letting go of a card here sends it off, or lets it fall back.
nonisolated enum CardDrag {
    /// How far a card has to go, as a share of its width.
    static let enough = 0.3

    static func swipe(moved: Double, heading: Double, width: Double, canPutOff: Bool) -> Swipe? {
        // A flick counts by where it was heading, but not if it was pulled back.
        let far = moved * heading > 0 && abs(heading) > abs(moved) ? heading : moved
        guard width > 0, abs(far) >= width * enough else { return nil }
        if far > 0 { return .done }
        return canPutOff ? .later : nil
    }
}
