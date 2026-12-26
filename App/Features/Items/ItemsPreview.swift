#if DEBUG
    import SwiftData
    import SwiftUI

    extension ItemsFeature {
        var scenes: [PreviewScene] {
            [
                PreviewScene(name: "items") { _ in AnyView(TabsView()) },
                PreviewScene(name: "items-empty", hasSample: false) { _ in AnyView(TabsView()) },
                PreviewScene(name: "items-editor") { AnyView(ItemEditor(item: nil, app: $0)) },
            ]
        }

        /// The clock in screenshots says 2 March 2027.
        func addSample(to context: ModelContext) {
            for (title, day) in [
                ("Pay the electric bill", "2027-02-26"), ("Return library books", "2027-03-02"),
                ("Dentist", "2027-03-04"), ("Picnic by the lake", "2027-03-13"),
            ] {
                guard let day = Day(day) else { continue }
                context.insert(Item(title: title, day: day))
            }
        }
    }
#endif
