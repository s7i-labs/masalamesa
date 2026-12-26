import SwiftData
import SwiftUI

/// The example feature. Copy its folder and its tests for your first one. Then delete them, and take the example out of
/// everything else that mentions it. This is the whole list, and the kit's own tests keep it right:
///
///     App/Features/Items/                         delete
///     App/Core/Items.swift                        delete
///     App/Shell/AllFeatures.swift                 its line
///     Tests/Unit/ItemsTests.swift                 delete
///     Tests/Unit/ItemsUpgradeTests.swift          delete, once yours has one
///     Tests/EndToEnd/ItemsJourneyTests.swift      delete, once yours has one
///     .claude/agents/builder.md                   the line about it
///     docs/testing.md                             the scene named in "Preview scenes"
///     metadata/scenes.toml                        its two App Store pictures
///     metadata/answers.md                         the row for what it saves
///     policy/10-items.html                        write yours
///     site/features/10-items.html                 write yours
///     site/pages/index.html                       its two pictures
///     site/drawings/items.svg                     draw yours
///     site/drawings/items-editor.svg              draw yours
struct ItemsFeature: FeatureParts {
    static let showsPast = Setting(key: "items.showsPast", usual: true, label: .Items.showPast) {
        String(localized: $0 ? .settingsOn : .settingsOff)
    }

    nonisolated var saved: [SavedKind] {
        [SavedKind(Item.self, title: .Items.title, sort: [SortDescriptor(\.dayText), SortDescriptor(\.title)]) {
            "\($0.dayText) \($0.title)"
        }]
    }

    var settings: [any AnySetting] {
        [Self.showsPast]
    }

    var tab: FeatureTab? {
        FeatureTab(title: .Items.title, symbol: "list.bullet", view: AnyView(ItemsView()))
    }

    func settingsRows(_ app: AppModel) -> AnyView {
        AnyView(Section {
            Toggle(.Items.showPast, isOn: app.settings.binding(Self.showsPast)).tint(.pickerTint)
        })
    }
}
