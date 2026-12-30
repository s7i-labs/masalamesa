import SwiftUI

@main
struct MainApp: App {
    @State private var app: AppModel

    init() {
        let app = Self.makeModel()
        _app = State(initialValue: app)
        app.features.forEach { $0.start(app) }
        app.world.record(.launched)
    }

    var body: some Scene {
        WindowGroup { RootView(app: app) }
    }

    private static func makeModel() -> AppModel {
        #if DEBUG
            if LaunchOptions.current.screen != nil || isRunningTests {
                return .preview(LaunchOptions.current, record: EventLog.record)
            }
        #endif
        return AppModel(world: .live(), options: .current)
    }

    #if DEBUG
        /// Simulator tests run inside the app, and shouldn't find or leave anything in it.
        private static var isRunningTests: Bool {
            ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        }
    #endif
}

struct RootView: View {
    let app: AppModel
    /// The preview scene to show, in debug builds.
    var screen = LaunchOptions.current.screen
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        app.features.reduce(AnyView(content)) { content, feature in feature.wrap(content, app) }
            .tint(.accent)
            .environment(app)
            .environment(\.calendar, app.world.calendar())
            .environment(\.timeZone, app.world.calendar().timeZone)
            .onChange(of: scenePhase) {
                if scenePhase == .active { app.becameActive() }
            }
        #if DEBUG
            .onChange(of: scenePhase, initial: true) { InFront.say(scenePhase == .active) }
        #endif
    }

    @ViewBuilder private var content: some View {
        if let store = app.store {
            screens.modelContainer(store)
        } else {
            StoreProblemView()
        }
    }

    @ViewBuilder private var screens: some View {
        #if DEBUG
            if let screen {
                PreviewScene.named(screen).view(app)
            } else {
                TabsView()
            }
        #else
            TabsView()
        #endif
    }
}

struct TabsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        TabView {
            ForEach(app.features.compactMap(\.tab), id: \.symbol) { tab in
                Tab { tab.view } label: { Label(tab.title, systemImage: tab.symbol) }
            }
            Tab { SettingsView() } label: { Label(.settingsTitle, systemImage: "gearshape") }
        }
    }
}
