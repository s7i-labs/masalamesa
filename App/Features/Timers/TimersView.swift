import SwiftData
import SwiftUI

struct TimersView: View {
    @Environment(AppModel.self) private var app
    @Environment(AlarmKeeper.self) private var keeper
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query(sort: \KitchenTimer.end) private var timers: [KitchenTimer]
    @State private var minutes = 10
    @State private var name = ""
    @FocusState private var isNaming: Bool
    @State private var didFail = false

    var body: some View {
        Page {
            if !keeper.canRing {
                Section {
                    Text(.Timers.cannotRing).font(.headline).foregroundStyle(.ink)
                    Text(.Timers.cannotRingText).foregroundStyle(.ink)
                    Button(.Timers.openSettings) {
                        if let settings = URL(string: UIApplication.openSettingsURLString) { openURL(settings) }
                    }
                }
            }
            Section {
                if timers.isEmpty { Text(.Timers.none).foregroundStyle(.ink) }
                ForEach(timers) { timer in
                    TimerRow(timer: timer).padding(.vertical, 6)
                }
            } header: {
                Text(.Timers.running).foregroundStyle(.inkSoft)
            }
            Section {
                Picker(.Timers.length, selection: $minutes) {
                    ForEach(Self.choices, id: \.self) { Text(.Timers.minutes(count: $0)).tag($0) }
                }
                .foregroundStyle(.ink)
                .pickerStyle(.menu)
                .tint(.accent)
                GrowingField(label: .Timers.name, text: $name)
                    .focused($isNaming)
                    .foregroundStyle(.ink)
                    .submitLabel(.done)
                    // A field that grows takes Return as a new line.
                    .onChange(of: name) {
                        guard name.contains("\n") else { return }
                        name = name.replacing("\n", with: " ")
                        isNaming = false
                    }
                Button(.Timers.start) {
                    let name = KitchenTimer.name(name) ?? String(localized: .Timers.usualName(count: minutes))
                    didFail = !app.startTimer(name, minutes: minutes, in: context)
                    if !didFail { self.name = "" }
                    isNaming = false
                }
                .buttonStyle(MainButtonStyle())
            } header: {
                Text(.Timers.new).foregroundStyle(.inkSoft)
            }
        }
        .navigationTitle(.Timers.title)
        .saveFailedAlert($didFail)
    }

    /// Every minute at first, when a minute matters.
    private static let choices = Array(1 ... 20) + Array(stride(from: 25, through: 60, by: 5))
        + [75, 90, 105, 120, 150, 180, 240, 300, 360, 480]
}

/// The same, over whatever someone was doing.
struct TimersSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TimersView().toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(.Timers.close, systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}
