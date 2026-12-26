import SwiftData
import SwiftUI

struct ItemsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Item.dayText), SortDescriptor(\Item.title)]) private var items: [Item]
    @State private var isAdding = false
    @State private var edited: Item?
    @State private var didFail = false

    var body: some View {
        let calendar = app.world.calendar()
        let today = Day(app.world.now(), in: calendar)
        let groups = ItemGroups(items, today: today, showsPast: app.settings[ItemsFeature.showsPast], day: \.day)
        NavigationStack {
            Page {
                section(.Items.coming, groups.coming, calendar)
                section(.Items.past, groups.past, calendar)
            }
            .overlay {
                switch groups.notice {
                case .empty: Placeholder(title: .Items.emptyTitle, symbol: "list.bullet", text: .Items.emptyText)
                case .onlyPast: Placeholder(title: .Items.onlyPastTitle, symbol: "checkmark", text: .Items.onlyPastText)
                case nil: EmptyView()
                }
            }
            .navigationTitle(.Items.title)
            .toolbar {
                Button(.Items.add, systemImage: "plus") { isAdding = true }
            }
        }
        .sheet(isPresented: $isAdding) { ItemEditor(item: nil, app: app) }
        .sheet(item: $edited) { ItemEditor(item: $0, app: app) }
        .saveFailedAlert($didFail)
    }

    @ViewBuilder private func section(
        _ title: LocalizedStringResource, _ items: [Item], _ calendar: Calendar
    ) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { item in
                    Button { edited = item } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).foregroundStyle(.ink)
                            if let day = item.day {
                                Text(day.shown(in: calendar)).font(.subheadline).foregroundStyle(.inkSoft)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                }
                .onDelete { delete($0.map { items[$0] }) }
            } header: {
                Text(title).foregroundStyle(.inkSoft)
            }
        }
    }

    private func delete(_ items: [Item]) {
        items.forEach(context.delete)
        didFail = !app.save(context)
    }
}
