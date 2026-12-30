import SwiftData
import SwiftUI

/// Their own note on a recipe, or a way to write one.
struct NoteView: View {
    enum Place {
        /// Above the recipe, where it's read before starting. Nothing if there's no note.
        case top
        /// Below it, to add one. Nothing if there's a note.
        case bottom
        /// With the ingredients, while they cook. Only to read.
        case ingredients
        /// Once the dish is done, when they know what to change.
        case finished
    }

    let recipe: Recipe
    let place: Place
    @Query private var notes: [RecipeNote]
    /// Opens the sheet to write it. That belongs to the screen, as turning the iPhone makes the steps anew.
    let write: () -> Void

    init(recipe: Recipe, place: Place, write: @escaping () -> Void = {}) {
        self.recipe = recipe
        self.place = place
        self.write = write
        let id = recipe.id
        _notes = Query(filter: #Predicate { $0.recipeID == id })
    }

    var body: some View {
        if let note = notes.first {
            if place != .bottom { card(note.text) }
        } else if place == .bottom || place == .finished {
            Button(action: write) {
                Label(
                    place == .finished ? .Recipes.noteNextTime : .Recipes.noteAdd, systemImage: "square.and.pencil"
                )
                .frame(minHeight: 44)
            }
            .bold()
            .tint(.accent)
        }
    }

    private func card(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(.Recipes.note).font(.headline).foregroundStyle(.ink)
            Text(text).foregroundStyle(.ink)
            if place != .ingredients {
                Button(.Recipes.noteEdit, action: write)
                    .bold()
                    .tint(.accent)
                    .frame(minHeight: 44)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.paperRaised, in: .rect(cornerRadius: 14))
    }
}

extension View {
    /// To write the note on a recipe.
    func noteSheet(_ recipe: Recipe, isPresented: Binding<Bool>) -> some View {
        modifier(NoteWriting(recipe: recipe, isWriting: isPresented))
    }
}

private struct NoteWriting: ViewModifier {
    let recipe: Recipe
    @Binding var isWriting: Bool
    @Query private var notes: [RecipeNote]

    init(recipe: Recipe, isWriting: Binding<Bool>) {
        self.recipe = recipe
        _isWriting = isWriting
        let id = recipe.id
        _notes = Query(filter: #Predicate { $0.recipeID == id })
    }

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isWriting) { NoteSheet(recipe: recipe, saved: notes.first?.text ?? "") }
    }
}

struct NoteSheet: View {
    let recipe: Recipe
    let saved: String
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isTyping: Bool
    @State private var text: String
    @State private var didFail = false

    init(recipe: Recipe, saved: String) {
        self.recipe = recipe
        self.saved = saved
        _text = State(initialValue: saved)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    GrowingField(label: .Recipes.note, text: $text)
                        .focused($isTyping)
                        .foregroundStyle(.ink)
                        .padding(14)
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                        .background(.paperRaised, in: .rect(cornerRadius: 14))
                        .contentShape(.rect)
                        .onTapGesture { isTyping = true }
                    // Not in the field, where the largest text would be cut off.
                    Text(.Recipes.noteExample).font(.subheadline).foregroundStyle(.inkSoft)
                }
                .padding(20)
            }
            .background(.paper)
            .navigationTitle(.Recipes.note)
            .editorToolbar(hasChanges: text != saved, canSave: text != saved) {
                didFail = !app.setNote(text, of: recipe, in: context)
                if !didFail { dismiss() }
            }
            .tint(.ink)
        }
        .onAppear { isTyping = true }
        .saveFailedAlert($didFail)
    }
}
