#if DEBUG
    import notify
    import SwiftData
    import SwiftUI

    extension AppModel {
        /// Nothing in it is real, and nothing it does is kept.
        static func preview(
            _ options: LaunchOptions = LaunchOptions(), record: @escaping (AppEvent) -> Void = { _ in }
        ) -> AppModel {
            let app = AppModel(world: .isolated(record: record), options: options)
            guard let scene = options.screen.map(PreviewScene.named) else { return app }
            if scene.hasSample, let context = app.store?.mainContext {
                app.features.forEach { $0.addSample(to: context) }
                _ = app.save(context)
            }
            scene.prepare(app)
            return app
        }
    }

    /// Tells `kit/lane shots` and `kit/store shots` whether the app is in front, so that they never take
    /// the Home Screen for one of ours. iOS forgets it when the app ends.
    enum InFront {
        private static let token: Int32 = {
            var token: Int32 = 0
            notify_register_check("\(Bundle.main.bundleIdentifier ?? "app").in-front", &token)
            return token
        }()

        static func say(_ isInFront: Bool) {
            notify_set_state(token, isInFront ? 1 : 0)
        }
    }

    extension PreviewScene {
        /// The features' scenes and the ones every app has.
        static var all: [PreviewScene] {
            AllFeatures.list.flatMap(\.scenes) + [
                PreviewScene(name: "settings") { _ in AnyView(SettingsView()) },
                PreviewScene(name: "store-problem", hasSample: false) { _ in AnyView(StoreProblemView()) },
            ]
        }

        static func named(_ name: String) -> PreviewScene {
            if name == "list" { return PreviewScene(name: name, hasSample: false) { _ in AnyView(SceneList()) } }
            guard let scene = all.first(where: { $0.name == name }) else {
                fatalError("No scene is called \(name). There are: \(all.map(\.name).joined(separator: ", "))")
            }
            return scene
        }
    }

    /// The names, one on each line, for the test that checks every scene. It then asks for them one by one with the
    /// notification "scene.<name>", and is told "scene.shown". Opening the app again for each would take twice as long.
    private struct SceneList: View {
        @State private var shown: (name: String, app: AppModel)?

        /// Not the simulator's setting: some simulators go on in the old look, and then light is checked twice and dark
        /// never.
        var body: some View {
            scene.preferredColorScheme(LaunchOptions.current.look.map { $0 == "dark" ? .dark : .light })
        }

        @ViewBuilder private var scene: some View {
            if let shown {
                RootView(app: shown.app, screen: shown.name)
                    .onAppear { DispatchQueue.main.async { notify_post("scene.shown") } }
                    .id(shown.name)
            } else {
                Text(PreviewScene.all.map(\.name).joined(separator: "\n"))
                    .onAppear(perform: listen)
            }
        }

        private func listen() {
            for name in PreviewScene.all.map(\.name) {
                var token: Int32 = 0
                notify_register_dispatch("scene.\(name)", &token, .main) { _ in
                    MainActor.assumeIsolated { show(name) }
                }
            }
        }

        private func show(_ name: String) {
            var options = LaunchOptions.current
            options.screen = name
            let app = AppModel.preview(options)
            app.features.forEach { $0.start(app) }
            shown = (name, app)
        }
    }
#endif
