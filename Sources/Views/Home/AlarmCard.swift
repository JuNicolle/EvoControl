import SwiftUI

/// Shown while the stove reports an alarm: what it is, why, and what to do.
struct AlarmCard: View {
    let store: StoveStore
    let alarm: StoveAlarm

    @State private var showHistory = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("\(alarm.label) · \(alarm.title)", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.red)
            if !store.canControl {
                Text("Dernière alarme connue, avant la perte de connexion.")
                    .font(.footnote.weight(.medium))
            }
            AlarmAdvice(alarm: alarm)
            Text("Avant de rallumer : attendez la fin de l'extinction sans couper le courant, vérifiez la cause et nettoyez le creuset.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            if store.isOn(.power) {
                Text("Éteignez le poêle avant d'acquitter l'alarme.")
                    .font(.footnote.weight(.medium))
            } else {
                Button("Acquitter l'alarme") {
                    Task { await store.acknowledgeAlarm() }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(!store.canControl || store.isBusy)
            }
            Button("Voir l'historique") { showHistory = true }
                .font(.footnote)
        }
        .card(highlight: .red.opacity(0.6))
        .sheet(isPresented: $showHistory) {
            NavigationStack {
                AlarmHistoryView(store: store)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("OK") { showHistory = false }
                        }
                    }
            }
            .tint(Theme.ember)
        }
    }
}
