import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var copy: SavedCopy?
    @State private var isSavingCopy = false
    @State private var didCopyFail = false

    var body: some View {
        NavigationStack {
            Page {
                ForEach(app.features, id: \.name) { $0.settingsRows(app) }
                Section {
                    Button(.settingsCopy, action: makeCopy).tint(.ink)
                    DeleteEverythingButton()
                } footer: {
                    Text(.settingsDataNote).foregroundStyle(.inkSoft)
                }
                Section {
                    if let policy = AppInfo.privacyPolicy { Link(.settingsPolicy, destination: policy) }
                    LabeledContent {
                        Text(AppInfo.version).foregroundStyle(.inkSoft)
                    } label: {
                        Text(.settingsVersion)
                    }
                }
            }
            .navigationTitle(.settingsTitle)
        }
        .fileExporter(
            isPresented: $isSavingCopy, document: copy, contentType: .plainText, defaultFilename: copy?.title
        ) { result in
            switch result {
            case .success: app.world.record(.copyMade)
            case let .failure(error):
                app.world.record(.failed(.export, error))
                didCopyFail = true
            }
        }
        .alert(.settingsCopyFailed, isPresented: $didCopyFail) {
            Button(.commonOk) {}
        } message: {
            Text(.settingsCopyFailedMessage)
        }
    }

    private func makeCopy() {
        copy = app.savedCopy()
        isSavingCopy = copy != nil
        didCopyFail = copy == nil
    }
}

private extension FeatureParts {
    var name: String {
        String(describing: type(of: self))
    }
}

struct DeleteEverythingButton: View {
    @Environment(AppModel.self) private var app
    @State private var isAsking = false
    @State private var didFail = false

    var body: some View {
        Button(.deleteAll, role: .destructive) { isAsking = true }
            .foregroundStyle(.danger)
            .alert(.deleteAllQuestion, isPresented: $isAsking) {
                Button(.commonDelete, role: .destructive) { didFail = !app.deleteEverything() }
                Button(.commonCancel, role: .cancel) {}
            } message: {
                Text(.deleteAllMessage)
            }
            // On the button's background, because one view can't have two alerts.
            .background {
                Color.clear.alert(.deleteAllFailed, isPresented: $didFail) {
                    Button(.commonOk) {}
                } message: {
                    Text(.deleteAllFailedMessage)
                }
            }
    }
}
