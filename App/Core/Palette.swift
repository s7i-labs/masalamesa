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
    static let paper = ColorPair(light: 0xFBF4E6, dark: 0x1A1420)
    /// Rows and cards.
    static let paperRaised = ColorPair(light: 0xFFFDF8, dark: 0x271F30)
    /// Text on paper.
    static let ink = ColorPair(light: 0x2A1B2E, dark: 0xF7EEDF)
    static let inkSoft = ColorPair(light: 0x65525F, dark: 0xC9B8C0)
    static let hairline = ColorPair(light: 0xE3D3B8, dark: 0x43374A)
    /// Large coloured areas, and the app's icon. Dark in both modes.
    static let field = ColorPair(light: 0x2E2A72, dark: 0x2A2660)
    static let onField = ColorPair(light: 0xFFFFFF, dark: 0xFBF4E6)
    static let onFieldSoft = ColorPair(light: 0xF6D9A0, dark: 0xF0CF95)
    /// Buttons and links on paper.
    static let accent = ColorPair(light: 0x37308A, dark: 0xF2B04C)
    /// Behind white: a switch's knob, or the chosen day in a date picker. The dark accent is too light for that.
    static let pickerTint = accent.mixed(with: field, by: 0.6)
    /// Deleting.
    static let danger = ColorPair(light: 0xB3261E, dark: 0xFF9A90)
}
