/// Every colour in the app, in light and dark mode. `PaletteTests` checks that text on them is easy to read.
nonisolated struct ColorPair: Equatable {
    let light: UInt32
    let dark: UInt32

    /// Partly another colour: 0 is all this one, and 1 all the other.
    func mixed(with other: ColorPair, by share: Double) -> ColorPair {
        func mix(_ one: UInt32, _ two: UInt32) -> UInt32 {
            [16, 8, 0].reduce(0) { sum, shift in
                let (start, end) = (Double((one >> shift) & 0xFF), Double((two >> shift) & 0xFF))
                return sum | UInt32((start + (end - start) * share).rounded()) << shift
            }
        }
        return ColorPair(light: mix(light, other.light), dark: mix(dark, other.dark))
    }
}

nonisolated enum Palette {
    /// Behind everything.
    static let paper = ColorPair(light: 0xFAF6EF, dark: 0x12151F)
    /// Rows and cards.
    static let paperRaised = ColorPair(light: 0xFFFFFF, dark: 0x1E2230)
    /// Text on paper.
    static let ink = ColorPair(light: 0x1B223D, dark: 0xFFF6E5)
    static let inkSoft = ColorPair(light: 0x5B5F70, dark: 0xB9BDCB)
    static let hairline = ColorPair(light: 0xE4DED3, dark: 0x343A4D)
    /// Behind the step someone is on, in the overview. A pale marigold.
    static let highlight = ColorPair(light: 0xFFE9B8, dark: 0x4A3A1C)
    /// Large coloured areas, and the app's icon. Dark in both modes.
    static let field = ColorPair(light: 0x1B223D, dark: 0x36416B)
    static let onField = ColorPair(light: 0xFFFFFF, dark: 0xFFF6E5)
    static let onFieldSoft = ColorPair(light: 0xFFD98A, dark: 0xFFDC96)
    /// Buttons and links on paper: the chile, and the only strong colour on most screens.
    static let accent = ColorPair(light: 0xB3261E, dark: 0xFFA08F)
    /// Behind white: a switch's knob, or the chosen day in a date picker. The dark accent is too light for that.
    static let pickerTint = accent.mixed(with: field, by: 0.6)
    // The brand's colours. Marigold and saffron are too light for text on paper: only draw with
    // them.
    static let chile = ColorPair(light: 0xC8241B, dark: 0xC8241B)
    static let coriander = ColorPair(light: 0x247545, dark: 0x247545)
    static let marigold = ColorPair(light: 0xF28C1E, dark: 0xF28C1E)
    static let saffron = ColorPair(light: 0xFFB72B, dark: 0xFFB72B)
    static let masa = ColorPair(light: 0xFFF6E5, dark: 0xFFF6E5)
    /// The molcajete, and nothing else.
    static let stone = ColorPair(light: 0x5D6A92, dark: 0x5D6A92)
    static let indigo = ColorPair(light: 0x1B223D, dark: 0x1B223D)
    /// Deleting.
    static let danger = ColorPair(light: 0xB3261E, dark: 0xFFA79E)
}
