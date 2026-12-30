import SwiftUI

/// A question under a step, such as "Is the meat ready?". Its answer opens over the recipe, for whoever wants it.
struct ReadyButton: View {
    let ready: Recipe.Ready
    @Environment(\.dynamicTypeSize) private var size
    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: {
            if size.isAccessibilitySize {
                Text(ready.question)
            } else {
                Label { Text(ready.question) } icon: { Image(systemName: "thermometer.medium") }
            }
        }
        .buttonStyle(QuietButtonStyle())
        .sheet(isPresented: $isOpen) { ReadySheet(ready: ready) }
    }
}

struct ReadySheet: View {
    let ready: Recipe.Ready
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(ready.question)
                        .font(.title2.bold())
                        .fontDesign(.serif)
                        .accessibilityAddTraits(.isHeader)
                    Text(ready.temperature(app.units)).font(.largeTitle.bold())
                    Text(ready.explanation)
                    Text(.Recipes.readySource).font(.footnote).foregroundStyle(.inkSoft)
                }
                .foregroundStyle(.ink)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(.paper)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.Recipes.readyClose, systemImage: "xmark") { dismiss() }
                }
            }
            .tint(.ink)
        }
        .presentationDetents([.medium, .large])
    }
}

extension Recipe.Ready {
    func temperature(_ units: Units) -> String {
        String(localized: units == .metric
            ? .Recipes.readyCelsius(celsius: celsius, fahrenheit: fahrenheit)
            : .Recipes.readyTemperature(degrees: fahrenheit))
    }

    var question: LocalizedStringResource {
        self == .fish ? .Recipes.readyFish : .Recipes.readyMeat
    }

    var explanation: LocalizedStringResource {
        switch self {
        case .poultry: .Recipes.readyPoultryText
        case .groundMeat: .Recipes.readyGroundMeatText
        case .wholeCut: .Recipes.readyWholeCutText
        case .fish: .Recipes.readyFishText
        }
    }
}
