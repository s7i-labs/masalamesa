import SwiftUI

extension View {
    /// A button at the top of the recipes that looks for new ones now, and the same by pulling the list down.
    func refreshesRecipes(_ result: Binding<RecipeBook.Result?>) -> some View {
        modifier(RefreshRecipes(result: result))
    }
}

private struct RefreshRecipes: ViewModifier {
    @Binding var result: RecipeBook.Result?

    @Environment(AppModel.self) private var app
    @State private var isAsking = false

    func body(content: Content) -> some View {
        content
            .refreshable { await refresh() }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { Task { await refresh() } } label: {
                        if isAsking {
                            ProgressView()
                        } else {
                            Label(.Recipes.refresh, systemImage: isFine ? "checkmark" : "arrow.clockwise")
                        }
                    }
                    .disabled(isAsking)
                    .accessibilityLabel(.Recipes.refresh)
                }
            }
            .task(id: result) { await clear() }
            .alert(.Recipes.refreshFailed, isPresented: shows(.failed)) {} message: { Text(.Recipes.refreshFailedText) }
            .alert(.Recipes.refreshWaits, isPresented: shows(.waits)) {} message: { Text(.Recipes.refreshWaitsText) }
    }

    private var isFine: Bool {
        result == .new || result == .same
    }

    private func refresh() async {
        guard !isAsking else { return }
        isAsking = true
        result = nil
        let found = await RecipeBook.current.refresh(app)
        isAsking = false
        result = found
        // Everyone else sees the check mark, and an alert is read out by itself.
        if found == .new { app.world.announce(String(localized: .Recipes.refreshNew)) }
        if found == .same { app.world.announce(String(localized: .Recipes.refreshSame)) }
    }

    /// The check mark turns back into the button.
    private func clear() async {
        guard isFine else { return }
        do { try await Task.sleep(for: .seconds(2)) } catch { return }
        result = nil
    }

    private func shows(_ wanted: RecipeBook.Result) -> Binding<Bool> {
        Binding { result == wanted } set: { if !$0, result == wanted { result = nil } }
    }
}
