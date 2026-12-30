/// Which features are on. Debug builds have them all. Other builds have only what app.toml says is "ready".
nonisolated struct Flags {
    /// From `-flag.<name> YES` or `NO` when a debug build is launched.
    var overrides: [String: Bool] = [:]

    func isOn(_ feature: Feature) -> Bool {
        #if DEBUG
            overrides[feature.name] ?? true
        #else
            feature.isReady
        #endif
    }
}
