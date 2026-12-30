import Foundation

/// Where the steps come to rest as they scroll, like the lines of a song: the current one in the middle.
nonisolated struct StepScroll: Equatable {
    /// Each step's top and bottom, from the top of the first one.
    var steps: [Int: ClosedRange<Double>] = [:]
    /// The height that shows.
    var height = 0.0
    /// How far down the current step's middle is, between the heading and the buttons: "it doesn't look centered", the
    /// owner said when it was higher.
    static let middle = 0.5

    /// Where a step is in the whole list. That starts with room for the first one to be in the middle.
    private func edges(_ step: Int) -> ClosedRange<Double>? {
        steps[step].map { $0.lowerBound + height * Self.middle ... $0.upperBound + height * Self.middle }
    }

    /// How far down it may be while a step is the current one. A step that fits has one place. One that's taller than
    /// the screen can be read from its top to its end.
    func rest(_ step: Int) -> ClosedRange<Double>? {
        guard let edges = edges(step), height > 0 else { return nil }
        let middle = (edges.lowerBound + edges.upperBound) / 2 - height * Self.middle
        guard edges.upperBound - edges.lowerBound > height else {
            // Never past its own top or end, which a step that only just fits would be.
            let place = min(max(middle, edges.upperBound - height), edges.lowerBound)
            return place ... place
        }
        return edges.lowerBound ... edges.upperBound - height
    }

    /// The same place as SwiftUI wants it: the point of the step that meets the same point of the screen, from 0 at the
    /// top to 1 at the bottom.
    func anchor(_ step: Int) -> Double? {
        guard let edges = edges(step), let rest = rest(step) else { return nil }
        let spare = height - (edges.upperBound - edges.lowerBound)
        return spare > 1 ? (edges.lowerBound - rest.lowerBound) / spare : 0
    }

    /// Whether a step shows, or a part of it, while another is the current one.
    func shows(_ step: Int, around current: Int) -> Bool {
        guard let edges = edges(step), let rest = rest(current) else { return step == current }
        return edges.overlaps(rest.lowerBound ... rest.upperBound + height)
    }

    /// The step that's current at this place, among some of them.
    func step(at offset: Double, among allowed: ClosedRange<Int>) -> Int? {
        allowed.filter { steps[$0] != nil }.min { distance($0, offset) < distance($1, offset) }
    }

    /// Where to stop when the finger lets go. One step at a time, or a hard flick would race past steps and start their
    /// timers. Never past the last one that's open.
    func stop(near offset: Double, from current: Int, last: Int = .max) -> Double? {
        let open = current - 1 ... max(current, min(current + 1, last))
        guard let step = step(at: offset, among: open), let rest = rest(step) else { return nil }
        return min(max(offset, rest.lowerBound), rest.upperBound)
    }

    private func distance(_ step: Int, _ offset: Double) -> Double {
        guard let rest = rest(step) else { return .infinity }
        return max(rest.lowerBound - offset, offset - rest.upperBound, 0)
    }
}
