import SwiftUI

extension View {
    /// Cancel and Save, asking before changes are thrown away.
    func editorToolbar(hasChanges: Bool, canSave: Bool, save: @escaping () -> Void) -> some View {
        modifier(EditorToolbar(hasChanges: hasChanges, canSave: canSave, save: save))
    }
}

private struct EditorToolbar: ViewModifier {
    let hasChanges: Bool
    let canSave: Bool
    let save: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isAsking = false

    func body(content: Content) -> some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.commonCancel) {
                        if hasChanges { isAsking = true } else { dismiss() }
                    }
                    // An alert, because a confirmation dialog leaves out its Keep editing button on an iPhone.
                    .alert(.editorDiscardQuestion, isPresented: $isAsking) {
                        Button(.editorDiscard, role: .destructive) { dismiss() }
                        Button(.editorKeep, role: .cancel) {}
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(.editorSave, action: save).disabled(!canSave)
                }
            }
            .interactiveDismissDisabled(hasChanges)
    }
}
