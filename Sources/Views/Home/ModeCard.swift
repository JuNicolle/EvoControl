import SwiftUI

/// Automatic/manual, Relax, and in manual mode the power and fan levels.
struct ModeCard: View {
    let store: StoveStore

    var body: some View {
        let automatic = store.isOn(.automatic)
        let relax = store.isOn(.relax)
        VStack(alignment: .leading, spacing: 14) {
            Picker("Mode", selection: binding(.automatic)) {
                Text("Manuel").tag(false)
                Text("Automatique").tag(true)
            }
            .pickerStyle(.segmented)

            Toggle(isOn: binding(.relax)) {
                Label("Mode silence", systemImage: "moon.zzz.fill")
                    .font(.subheadline)
            }

            if !automatic && !relax {
                LevelPicker(store: store, setting: .power, title: "Puissance", systemImage: "bolt.fill")
                LevelPicker(store: store, setting: .fan1, title: "Ventilateur", systemImage: "fan.fill")
                if store.snapshot?.fan2Speed != nil {
                    LevelPicker(store: store, setting: .fan2, title: "Ventilateur 2", systemImage: "fan.fill")
                }
                if store.snapshot?.fan3Speed != nil {
                    LevelPicker(store: store, setting: .fan3, title: "Ventilateur 3", systemImage: "fan.fill")
                }
            } else {
                Text(
                    automatic
                        ? "Le poêle règle seul sa puissance et ses ventilateurs."
                        : "Désactivez le mode silence pour régler puissance et ventilateurs."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .card()
        .animation(.snappy, value: automatic || relax)
        .selectionHaptic([automatic, relax])
    }

    private func binding(_ toggle: StoveToggle) -> Binding<Bool> {
        Binding {
            store.isOn(toggle)
        } set: { on in
            Task { await store.set(toggle, on: on) }
        }
    }
}
