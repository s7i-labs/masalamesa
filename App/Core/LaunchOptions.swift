/// What a debug build is told when it's launched, for screenshots and tests. Other builds ignore it all.
///
///     -screen settings        one of the preview scenes, with invented data and a fixed clock. `list` names them all
///     -look dark              with -screen list, shows them in dark or light, whatever the simulator is set to
///     -startFresh YES         deletes everything saved before the app opens
///     -downloads NO           keeps to the recipes that come with the app, so that a test always finds the same
///     -flag.timer NO          turns a feature in app.toml off or on
///
/// iOS has its own for the largest text: -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL
nonisolated struct LaunchOptions: Equatable {
    var screen: String?
    var look: String?
    var startsFresh = false
    var downloads = true
    var flags: [String: Bool] = [:]

    init(_ arguments: [String] = []) {
        for (name, value) in zip(arguments, arguments.dropFirst()) {
            switch name {
            case "-screen": screen = value
            case "-look": look = value
            case "-startFresh": startsFresh = value == "YES"
            case "-downloads": downloads = value != "NO"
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
