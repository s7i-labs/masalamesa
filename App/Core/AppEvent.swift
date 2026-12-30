import Foundation

/// What the app did, for the log, the tests and agents. Declared once, here.
/// No case may carry anything a person typed: only kinds, counts and codes. That's why the log can show them all.
nonisolated enum AppEvent: Equatable {
    case launched
    case storeOpened
    case saved
    case copyMade
    case deletedEverything
    case timerStarted(minutes: Int)
    /// Left out are those this version can't read, or that have a mistake.
    case recipesDownloaded(count: Int, leftOut: Int)
    case alarmsChanged(added: Int, removed: Int)
    case failed(Task, domain: String, code: Int)

    enum Task {
        case openStore, save, export, deleteEverything, askForAlarms, setAlarm, removeAlarm
        case readRecipes, downloadRecipes
    }

    /// Leaves out the error's message, which can quote what was saved.
    static func failed(_ task: Task, _ error: any Error) -> AppEvent {
        .failed(task, domain: (error as NSError).domain, code: (error as NSError).code)
    }
}
