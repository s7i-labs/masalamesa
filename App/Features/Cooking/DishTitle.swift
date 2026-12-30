import SwiftUI

/// The dish's name at the top while cooking. iOS's own title cuts a long name off, and this one takes two lines.
/// With another dish on, it's a menu to turn to that one.
struct DishTitle: View {
    let title: String
    let others: [Recipe]
    let turn: (Recipe) -> Void

    var body: some View {
        if others.isEmpty {
            name.accessibilityAddTraits(.isHeader)
        } else {
            HStack(spacing: 6) {
                name
                Image(systemName: "chevron.down.circle.fill").font(.footnote).foregroundStyle(.inkSoft)
            }
            .accessibilityHidden(true)
            .frame(minHeight: 44)
            // Over the name and not around it: a menu's label never wraps here, and ran under the buttons. The menu
            // takes only the size its label asks for, so that's the size of the name.
            .overlay {
                GeometryReader { menu($0.size) }
            }
        }
    }

    private func menu(_ size: CGSize) -> some View {
        Menu {
            Section(.Cooking.alsoCooking) {
                ForEach(others) { other in Button(other.title) { turn(other) } }
            }
        } label: {
            Color.clear.frame(width: size.width, height: size.height).contentShape(.rect)
        }
        .accessibilityLabel(Text(title))
    }

    private var name: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.ink)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            // The bar offers the height of one line.
            .fixedSize(horizontal: false, vertical: true)
            // iOS's own bar stops growing here too, and the name is large on the screen behind.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}
