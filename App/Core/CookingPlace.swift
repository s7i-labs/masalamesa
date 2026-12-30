/// Where someone is in a recipe. The steps come in the recipe's order, with one more place at the end.
nonisolated struct CookingPlace: Equatable {
    let total: Int
    /// The step they're on, from 0. At `total`, the steps are over.
    private(set) var current = 0
    /// The steps they've gone past. Going back to look something up doesn't undo them.
    private(set) var doneCount = 0

    /// One "d" for each step that's done, then one "b" for each step back from there. Never change the letters after a
    /// release. The first test build could also put a step off, saved as "l". What it did after that was in another
    /// order, so it's read up to there: seeing a step again is better than missing one.
    init(total: Int, saved: String = "") {
        self.total = total
        let done = saved.prefix { $0 == "d" }.count
        let back = saved.dropFirst(done).prefix { $0 == "b" }.count
        doneCount = min(total, done)
        current = max(0, doneCount - back)
    }

    var saved: String {
        String(repeating: "d", count: doneCount) + String(repeating: "b", count: max(0, doneCount - current))
    }

    /// They read on past a step that still waits for a timer. That finishes nothing, starts nothing and isn't saved.
    var isAhead: Bool {
        current > doneCount
    }

    mutating func look(at step: Int) {
        current = min(total, max(0, step))
    }

    /// How far a move takes the cooking, and the step they read if that's further on. `open` is as far as the timers
    /// let the cooking be. Two quick swipes are one move, so it cooks the open steps on the way, or their timers
    /// wouldn't start.
    func move(to step: Int, open: Int) -> (cook: Int?, look: Int?) {
        let last = max(open, doneCount)
        if isAhead, step > doneCount { return (nil, step) }
        return (min(step, last), step > last ? step : nil)
    }

    /// Gives the steps this finishes for the first time. Only those start their timers.
    mutating func go(to step: Int) -> Range<Int> {
        current = min(total, max(0, step))
        let before = doneCount
        doneCount = max(doneCount, current)
        return before ..< doneCount
    }
}
