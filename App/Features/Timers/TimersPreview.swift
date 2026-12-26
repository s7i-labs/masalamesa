#if DEBUG
    import SwiftData
    import SwiftUI

    extension TimersFeature {
        var scenes: [PreviewScene] {
            [
                PreviewScene(name: "timers") { _ in AnyView(NavigationStack { TimersView() }) },
                PreviewScene(name: "timers-cannot-ring", prepare: Self.refuse) { _ in
                    AnyView(NavigationStack { TimersView() })
                },
            ]
        }

        private static func refuse(_ app: AppModel) {
            (app.world.alarms as? PretendAlarms)?.answer = .refused
        }

        /// The clock in screenshots says 9:41 on 2 March 2027. One is done, and one has a while to go.
        func addSample(to context: ModelContext) {
            let now = World.isolated().now()
            context.insert(KitchenTimer(name: "Macaroni", end: now.addingTimeInterval(-20)))
            context.insert(KitchenTimer(name: "Chili", end: now.addingTimeInterval(18 * 60 + 25)))
        }
    }
#endif
