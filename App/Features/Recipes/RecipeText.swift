import Foundation

extension Recipe {
    /// All of it in plain words, for someone who doesn't have the app. The allergens and "sample" go along, as whoever
    /// gets it can't look them up.
    func words(_ batch: Batch, _ units: Units) -> String {
        parts(batch, units).map { $0.joined(separator: "\n") }.joined(separator: "\n\n")
    }

    /// The same for paper, to read from the counter: one page for most recipes.
    func page(_ batch: Batch, _ units: Units) -> String {
        let blocks = parts(batch, units).enumerated().map { index, lines in
            let heading = index == 0 ? "h1" : "h2"
            // The note that it's a sample is one line, and no heading.
            let first = lines.count == 1 ? Self.block("p", lines[0]) : Self.block(heading, lines[0])
            return first + lines.dropFirst().map { Self.block("p", $0) }.joined()
        }
        let style = [
            // swiftlint:disable:next english_phrase - a style, which nobody reads
            "body{font:11pt Georgia,serif}", "h1{font-size:20pt;margin:0}", "h2{font-size:13pt;margin:12pt 0 3pt}",
            "p{margin:3pt 0}",
        ].joined()
        return "<html><head><style>\(style)</style></head><body>\(blocks.joined())</body></html>"
    }

    /// A downloaded recipe is only text here too, whatever is in it.
    static func block(_ tag: String, _ text: String) -> String {
        let safe = text.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;")
        return "<\(tag)>\(Units.fractions(safe).replacing("\n", with: "<br>"))</\(tag)>"
    }

    private func parts(_ batch: Batch, _ units: Units) -> [[String]] {
        let people = String(localized: .Recipes.serves(count: batch.serves(serves)))
        let heading = [title, "\(RecipeTime.words(minutes)) · \(people)"]
        let note = sample ? [String(localized: .Recipes.sampleNote)] : []
        let amounts = ingredients.map { $0.scaled(batch, units) }.map { "• \($0.amount) \($0.name)" }
        let timers = batch == .whole ? [] : [String(localized: .Recipes.batchNote)]
        let allergens = labels.allergens.isEmpty
            ? [String(localized: .Recipes.noAllergens)] : labels.allergens.map { String(localized: $0.line) }
        let facts = labels.facts.map { String(localized: $0) }.joined(separator: " · ")
        let parts: [[String]] = [
            heading, note,
            [String(localized: .Recipes.ingredients)] + amounts + timers,
            part(.Recipes.prep, prep, units, from: 1), part(.Recipes.cook, cook, units, from: prep.count + 1),
            [String(localized: .Recipes.allergens), facts] + allergens + [String(localized: .Recipes.allergenNote)],
        ]
        return parts.filter { !$0.isEmpty }
    }

    private func part(_ title: LocalizedStringResource, _ steps: [Step], _ units: Units, from first: Int) -> [String] {
        if steps.isEmpty { return [] }
        return [String(localized: title)] + steps.map { $0.shown(in: units) }.enumerated().map { offset, step in
            // With the question, or it could pass for the oven's temperature.
            let ready = step.ready.map {
                "\(String(localized: $0.question)) \($0.temperature(units)). \(String(localized: $0.explanation))"
            }
            let checks = (step.timer?.checks ?? []).map {
                String(localized: .Recipes.checkAfter(time: RecipeTime.words($0.minutes), name: $0.name))
            }
            let text = "\(first + offset). \(step.text)"
            return ([text, step.timer?.label] + checks + [step.reminder, ready]).compactMap(\.self)
                .joined(separator: "\n   ")
        }
    }
}
