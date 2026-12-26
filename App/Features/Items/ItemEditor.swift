import SwiftData
import SwiftUI

struct ItemEditor: View {
    /// Nil for a new one.
    let item: Item?

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ItemDraft
    @State private var didFail = false
    private let original: ItemDraft

    init(item: Item?, app: AppModel) {
        self.item = item
        let today = Day(app.world.now(), in: app.world.calendar())
        original = ItemDraft(title: item?.title ?? "", day: item?.day ?? today)
        _draft = State(initialValue: original)
    }

    var body: some View {
        let calendar = app.world.calendar()
        NavigationStack {
            Page {
                GrowingField(label: .Items.itemTitle, text: $draft.title)
                DatePicker(
                    .Items.day,
                    selection: Binding { draft.day.date(in: calendar) } set: { draft.day = Day($0, in: calendar) },
                    displayedComponents: .date
                )
                .tint(.pickerTint)
                .remadeAtEachTextSize()
            }
            .navigationTitle(item == nil ? .Items.newTitle : .Items.editTitle)
            .editorToolbar(hasChanges: draft != original, canSave: draft.canSave, save: save)
        }
        .saveFailedAlert($didFail)
    }

    private func save() {
        if let item {
            item.title = draft.title.trimmed
            item.dayText = draft.day.text
        } else {
            context.insert(Item(title: draft.title.trimmed, day: draft.day))
        }
        if app.save(context) { dismiss() } else { didFail = true }
    }
}
