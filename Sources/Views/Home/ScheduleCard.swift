import SwiftUI

/// Weekly schedule on/off and access to its editor.
struct ScheduleCard: View {
    let store: StoveStore
    @State private var showSchedule = false

    var body: some View {
        HStack(spacing: 12) {
            Button {
                showSchedule = true
            } label: {
                HStack {
                    Label("Horaires", systemImage: "clock.fill")
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.forward")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(minHeight: 32)
                .contentShape(.rect)
            }
            .accessibilityIdentifier("openSchedule")
            Toggle(
                "Programmation horaire",
                isOn: Binding {
                    store.isOn(.chrono)
                } set: { on in
                    Task { await store.set(.chrono, on: on) }
                }
            )
            .labelsHidden()
        }
        .card()
        .sheet(isPresented: $showSchedule) {
            ScheduleView(store: store)
        }
    }
}
