import SwiftUI

/// In place of everything else when what's saved can't be opened. Nothing is deleted unless the person asks.
struct StoreProblemView: View {
    var body: some View {
        Page {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text(.problemTitle)
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(.problemMessage)
                }
                .padding(.vertical, 8)
                if let mail = URL(string: "mailto:\(AppInfo.supportEmail)") {
                    Link(.problemContact, destination: mail)
                }
            }
            Section {
                DeleteEverythingButton()
            } footer: {
                Text(.problemDeleteNote).foregroundStyle(.inkSoft)
            }
        }
    }
}
