/// What a debug build is told when it's launched, for screenshots and tests. Other builds ignore it all.
///
///     -screen settings        one of the preview scenes, with invented data and a fixed clock. `list` names them all
///     -startFresh YES         deletes everything saved before the app opens
///     -flag.timer NO          turns a feature in app.toml off or on
///
/// iOS has its own for the largest text: -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL
nonisolated struct LaunchOptions: Equatable {
    var screen: String?
    var startsFresh = false
    var flags: [String: Bool] = [:]

    init(_ arguments: [String] = []) {
        for (name, value) in zip(arguments, arguments.dropFirst()) {
            switch name {
            case "-screen": screen = value
            case "-startFresh": startsFresh = value == "YES"
            case _ where name.hasPrefix("-flag."): flags[String(name.dropFirst(6))] = value == "YES"
            default: break
            }
        }
    }

    static var current: LaunchOptions {
        #if DEBUG
            LaunchOptions(CommandLine.arguments)
        #else
            LaunchOptions()
        #endif
    }
}
