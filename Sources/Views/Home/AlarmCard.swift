import SwiftUI

/// Shown while the stove reports an alarm; it can only be acknowledged once off.
struct AlarmCard: View {
    let store: StoveStore
    let alarmCode: UInt8

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Alarme \(alarmCode)", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.red)
            if store.isOn(.power) {
                Text("Éteignez le poêle avant d'acquitter l'alarme.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Button("Acquitter l'alarme") {
                    Task { await store.acknowledgeAlarm() }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(!store.canControl || store.isBusy)
            }
        }
        .card(highlight: .red.opacity(0.6))
    }
}
