/// What the editor holds until it's saved.
nonisolated struct ItemDraft: Equatable {
    var title = ""
    var day: Day

    var canSave: Bool {
        !title.trimmed.isEmpty
    }
}

/// The list as it's shown: what's coming first, then what's past, newest first.
nonisolated struct ItemGroups<Item> {
    enum Notice {
        /// Nothing was ever added.
        case empty
        /// There are only past ones, and the person hides those.
        case onlyPast
    }

    let coming: [Item]
    let past: [Item]
    let notice: Notice?

    /// The items must be sorted by day. One whose day can't be read counts as coming, so that it isn't lost from sight.
    init(_ items: [Item], today: Day, showsPast: Bool, day: (Item) -> Day?) {
        func isPast(_ item: Item) -> Bool {
            day(item).map { $0 < today } ?? false
        }
        coming = items.filter { !isPast($0) }
        past = showsPast ? items.filter(isPast).reversed() : []
        notice = items.isEmpty ? .empty : coming.isEmpty && past.isEmpty ? .onlyPast : nil
    }
}
