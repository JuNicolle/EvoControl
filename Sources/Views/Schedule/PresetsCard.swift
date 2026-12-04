import SwiftUI

/// The temperatures behind "Confort" and "Éco".
struct PresetsCard: View {
    let store: StoveStore

    var body: some View {
        VStack(spacing: 10) {
            row(.comfortPreset, title: "Confort", slot: .comfort)
            row(.economyPreset, title: "Éco", slot: .economy)
        }
        .card()
        .disabled(!store.canControl)
        .selectionHaptic([store.value(.comfortPreset), store.value(.economyPreset)])
    }

    private func row(_ setting: StoveSetting, title: String, slot: ChronoSlot) -> some View {
        let value = store.value(setting) ?? setting.range.lowerBound
        return Stepper(
            value: Binding {
                value
            } set: {
                store.set(setting, to: $0)
            },
            in: setting.range, step: setting.step
        ) {
            HStack {
                Label(title, systemImage: slot.systemImage)
                    .foregroundStyle(Theme.color(for: slot))
                Spacer()
                Text("\(value.formatted(.number.precision(.fractionLength(1)))) °C")
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .font(.subheadline.weight(.semibold))
        }
    }
}
