#if !targetEnvironment(macCatalyst)
    import AlarmKit
    import AppIntents

    /// What a timer's alarm tells the widget, which can't read the app's data. Both are built with this file.
    nonisolated struct TimerAlarm: AlarmMetadata {
        let name: String
    }

    /// What the buttons on the Lock Screen and in the Dynamic Island do. iOS runs them in the app, which it opens in
    /// the background if it has to. The app fills these in when it's launched, and in the widget they're never used.
    enum TimerButtons {
        static var addMinute: @MainActor @Sendable (UUID) async -> Void = { _ in }
        static var cancel: @MainActor @Sendable (UUID) async -> Void = { _ in }
    }

    struct AddMinuteIntent: LiveActivityIntent {
        static let title = LocalizedStringResource("addMinute", table: "Timers")
        /// Only for the button: it makes no sense in Shortcuts, which can't know the alarm.
        static let isDiscoverable = false

        @Parameter(title: LocalizedStringResource("title", table: "Timers")) var alarm: String

        init() {}

        init(alarm: UUID) {
            self.alarm = alarm.uuidString
        }

        func perform() async throws -> some IntentResult {
            if let id = UUID(uuidString: alarm) { await TimerButtons.addMinute(id) }
            return .result()
        }
    }

    struct CancelTimerIntent: LiveActivityIntent {
        static let title = LocalizedStringResource("cancel", table: "Timers")
        static let isDiscoverable = false

        @Parameter(title: LocalizedStringResource("title", table: "Timers")) var alarm: String

        init() {}

        init(alarm: UUID) {
            self.alarm = alarm.uuidString
        }

        func perform() async throws -> some IntentResult {
            if let id = UUID(uuidString: alarm) { await TimerButtons.cancel(id) }
            return .result()
        }
    }
#endif
