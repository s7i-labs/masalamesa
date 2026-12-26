import SwiftUI

extension Color {
    /// SwiftUI can ask for the colour on any thread. If this belonged to the main one, the app would sometimes crash.
    nonisolated init(_ pair: ColorPair) {
        self.init(uiColor: UIColor { @Sendable look in
            let hex = look.userInterfaceStyle == .dark ? pair.dark : pair.light
            let part = { (shift: UInt32) in CGFloat((hex >> shift) & 0xFF) / 255 }
            return UIColor(red: part(16), green: part(8), blue: part(0), alpha: 1)
        })
    }
}

/// The palette's names, for use as `.foregroundStyle(.ink)`.
extension ShapeStyle where Self == Color {
    static var paper: Color {
        Color(Palette.paper)
    }

    static var paperRaised: Color {
        Color(Palette.paperRaised)
    }

    static var ink: Color {
        Color(Palette.ink)
    }

    static var inkSoft: Color {
        Color(Palette.inkSoft)
    }

    static var hairline: Color {
        Color(Palette.hairline)
    }

    static var field: Color {
        Color(Palette.field)
    }

    static var onField: Color {
        Color(Palette.onField)
    }

    static var onFieldSoft: Color {
        Color(Palette.onFieldSoft)
    }

    static var accent: Color {
        Color(Palette.accent)
    }

    static var pickerTint: Color {
        Color(Palette.pickerTint)
    }

    static var danger: Color {
        Color(Palette.danger)
    }

    static var chile: Color {
        Color(Palette.chile)
    }

    static var coriander: Color {
        Color(Palette.coriander)
    }

    static var marigold: Color {
        Color(Palette.marigold)
    }

    static var saffron: Color {
        Color(Palette.saffron)
    }

    static var stone: Color {
        Color(Palette.stone)
    }

    static var masa: Color {
        Color(Palette.masa)
    }

    /// Not `indigo`, which is iOS's own.
    static var deepIndigo: Color {
        Color(Palette.indigo)
    }
}

extension SavedSettings {
    /// For a Toggle, Picker or TextField.
    func binding<Value>(_ setting: Setting<Value>) -> Binding<Value> {
        Binding { self[setting] } set: { self[setting] = $0 }
    }
}

extension View {
    func saveFailedAlert(_ isPresented: Binding<Bool>) -> some View {
        alert(.saveFailed, isPresented: isPresented) {
            Button(.commonOk) {}
        } message: {
            Text(.saveFailedMessage)
        }
    }

    func remadeAtEachTextSize() -> some View {
        modifier(RemadeAtEachTextSize())
    }
}

/// A text field that grows with what's typed, so nothing is cut off at the largest text size.
struct GrowingField: View {
    let label: LocalizedStringResource
    @Binding var text: String

    var body: some View {
        // iOS's own grey for the prompt is too faint to read easily.
        TextField(label, text: $text, prompt: Text(label).foregroundStyle(.inkSoft), axis: .vertical)
            .remadeAtEachTextSize()
    }
}

/// For fields and date pickers. Without it, their rows keep an old height when the text size changes.
private struct RemadeAtEachTextSize: ViewModifier {
    @Environment(\.dynamicTypeSize) private var size

    func body(content: Content) -> some View {
        content.id(size)
    }
}

/// A Form in the app's colours: paper behind, and raised rows. Every screen of rows is one.
struct Page<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form {
            Group { content }
                .listRowBackground(Color.paperRaised)
                .listRowSeparatorTint(.hairline)
        }
        .scrollContentBackground(.hidden)
        .background(.paper)
    }
}

/// For a list with nothing in it. ContentUnavailableView's own grey is too faint to read easily.
struct Placeholder: View {
    let title: LocalizedStringResource
    let symbol: String
    let text: LocalizedStringResource

    var body: some View {
        ContentUnavailableView {
            Label { Text(title).foregroundStyle(.ink) } icon: { Image(systemName: symbol).foregroundStyle(.inkSoft) }
        } description: {
            Text(text).foregroundStyle(.inkSoft)
        }
    }
}

/// The one thing most people came to the screen to do.
struct MainButtonStyle: ButtonStyle {
    var fill = Color.chile
    @Environment(\.dynamicTypeSize) private var size

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(.masa)
            .padding(.horizontal, size.isAccessibilitySize ? 8 : 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(fill, in: .rect(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.saffron, lineWidth: 1.5) }
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(.rect)
    }
}

/// Anything else there is to do beside it.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(.accent)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minWidth: 44, minHeight: 44)
            .background(.paperRaised, in: .rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.hairline) }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.rect)
    }
}
