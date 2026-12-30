#if !targetEnvironment(macCatalyst)
    import AppIntents

    /// What Siri runs, in the app, which iOS opens in the background if it has to. The app fills these in when it's
    /// launched.
    enum StepActions {
        static var next: @MainActor @Sendable () async -> String = { "" }
        static var current: @MainActor @Sendable () async -> String = { "" }
    }

    struct NextStepIntent: AppIntent {
        static let title = LocalizedStringResource("voiceNext", table: "Cooking")
        /// The phone may have locked itself on the counter.
        static let authenticationPolicy = IntentAuthenticationPolicy.alwaysAllowed

        func perform() async throws -> some IntentResult & ProvidesDialog {
            let words = await StepActions.next()
            return .result(dialog: "\(words)")
        }
    }

    struct ReadStepIntent: AppIntent {
        static let title = LocalizedStringResource("voiceRepeat", table: "Cooking")
        static let authenticationPolicy = IntentAuthenticationPolicy.alwaysAllowed

        func perform() async throws -> some IntentResult & ProvidesDialog {
            let words = await StepActions.current()
            return .result(dialog: "\(words)")
        }
    }

    // swiftlint:disable english_phrase - what people say has to be a literal, and iOS reads it when the app is built

    /// Works with Siri as soon as the app is installed. Each has to have the app's name in it.
    struct StepShortcuts: AppShortcutsProvider {
        static var appShortcuts: [AppShortcut] {
            AppShortcut(
                intent: NextStepIntent(),
                phrases: [
                    "Next step in \(.applicationName)",
                    "\(.applicationName) next step",
                    "Go to the next step in \(.applicationName)",
                ],
                shortTitle: LocalizedStringResource("voiceNext", table: "Cooking"), systemImageName: "arrow.down"
            )
            AppShortcut(
                intent: ReadStepIntent(),
                phrases: [
                    "Read the step in \(.applicationName)",
                    "Repeat the step in \(.applicationName)",
                    "\(.applicationName) repeat",
                ],
                shortTitle: LocalizedStringResource("voiceRepeat", table: "Cooking"), systemImageName: "text.bubble"
            )
        }
    }

    // swiftlint:enable english_phrase
#endif
