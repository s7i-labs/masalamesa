import SwiftUI
import Testing
@testable import MasalaMesa

/// WCAG AA: text needs a contrast of 4.5 to 1 with what's behind it, in light and dark mode.
/// Add a pair here when text first sits on a new colour.
struct PaletteTests {
    private static let pairs: [(name: String, colors: [ColorPair])] = [
        ("ink on paper", [Palette.ink, Palette.paper]),
        ("ink on paperRaised", [Palette.ink, Palette.paperRaised]),
        ("inkSoft on paper", [Palette.inkSoft, Palette.paper]),
        ("inkSoft on paperRaised", [Palette.inkSoft, Palette.paperRaised]),
        ("accent on paper", [Palette.accent, Palette.paper]),
        ("accent on paperRaised", [Palette.accent, Palette.paperRaised]),
        ("danger on paper", [Palette.danger, Palette.paper]),
        ("danger on paperRaised", [Palette.danger, Palette.paperRaised]),
        ("onField on field", [Palette.onField, Palette.field]),
        ("onFieldSoft on field", [Palette.onFieldSoft, Palette.field]),
        ("masa on chile", [Palette.masa, Palette.chile]),
        ("ink on hairline, a quiet button", [Palette.ink, Palette.hairline]),
        ("ink on highlight", [Palette.ink, Palette.highlight]),
        ("inkSoft on highlight", [Palette.inkSoft, Palette.highlight]),
        ("paper on ink, what's chosen", [Palette.paper, Palette.ink]),
        ("white on pickerTint", [ColorPair(light: 0xFFFFFF, dark: 0xFFFFFF), Palette.pickerTint]),
    ]

    @Test func textIsEasyToRead() {
        for (name, colors) in Self.pairs {
            #expect(Self.contrast(colors[0].light, colors[1].light) >= 4.5, "\(name), light")
            #expect(Self.contrast(colors[0].dark, colors[1].dark) >= 4.5, "\(name), dark")
        }
    }

    /// SwiftUI works some colours out away from the main thread, and that once crashed the app.
    @Test func coloursCanBeReadOnAnyThread() async {
        let ink = UIColor(Color(Palette.ink))
        let red = await Task.detached {
            var red: CGFloat = 0
            ink.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
                .getRed(&red, green: nil, blue: nil, alpha: nil)
            return red
        }.value
        #expect(abs(red - 0x1B / 255) < 0.01)
    }

    @Test func theSumIsRight() {
        #expect(abs(Self.contrast(0x000000, 0xFFFFFF) - 21) < 0.01)
        #expect(abs(Self.contrast(0x777777, 0xFFFFFF) - 4.48) < 0.01)
    }

    /// SwiftUI does this now and then. It once crashed, and only sometimes.
    @Test func aColorCanBeReadOffTheMainThread() async {
        let red = await Self.redOffTheMainThread(Color(ColorPair(light: 0xFF0000, dark: 0x000000)))
        #expect(red == 1)
    }

    @concurrent private nonisolated static func redOffTheMainThread(_ color: Color) async -> CGFloat? {
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).cgColor.components?.first
    }

    private static func contrast(_ one: UInt32, _ other: UInt32) -> Double {
        let (low, high) = (min(luminance(one), luminance(other)), max(luminance(one), luminance(other)))
        return (high + 0.05) / (low + 0.05)
    }

    private static func luminance(_ color: UInt32) -> Double {
        zip([16, 8, 0], [0.2126, 0.7152, 0.0722]).reduce(0) { sum, part in
            let value = Double((color >> part.0) & 0xFF) / 255
            return sum + part.1 * (value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4))
        }
    }
}
