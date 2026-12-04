import SwiftUI

/// Weekly schedule editor: pick a mode, then drag on the 24 h wheel. Nothing reaches
/// the stove before "Envoyer au poêle".
struct ScheduleView: View {
    let store: StoveStore

    @Environment(\.dismiss) private var dismiss
    @State private var day = ScheduleView.today
    @State private var brush: ChronoSlot = .comfort
    @State private var showCopy = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let schedule = store.schedule {
                    editor(schedule)
                } else {
                    VStack(spacing: 16) {
                        if store.errorMessage == nil && store.canControl {
                            ProgressView("Lecture de la programmation…")
                        } else {
                            Text(store.errorMessage ?? "Poêle non connecté.")
                                .multilineTextAlignment(.center)
                            Button("Réessayer") { Task { await store.loadSchedule() } }
                                .disabled(!store.canControl)
                        }
                    }
                    .padding(40)
                }
            }
            .background(Theme.background)
            .safeAreaInset(edge: .bottom) { sendButton }
            .navigationTitle("Horaires")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") {
                        if store.isScheduleDirty { confirmDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog("Modifications non envoyées", isPresented: $confirmDiscard) {
                        Button("Abandonner les modifications", role: .destructive) {
                            store.discardScheduleChanges()
                            dismiss()
                        }
                    }
                }
            }
        }
        .tint(Theme.ember)
        .interactiveDismissDisabled(store.isScheduleDirty)
        .task(id: store.canControl) { await store.loadSchedule() }
    }

    private func editor(_ schedule: ChronoSchedule) -> some View {
        VStack(spacing: 18) {
            DayPicker(selection: $day)
            DayWheel(daySlots: schedule.slots(for: day), brush: brush) { indices in
                var updated = schedule
                var slots = schedule.slots(for: day)
                for index in indices { slots[index] = brush }
                updated.setSlots(slots, for: day)
                return updated.slots(for: day)
            } commit: { slots in
                var updated = schedule
                updated.setSlots(slots, for: day)
                store.updateSchedule(updated)
            }
            BrushPicker(selection: $brush, program: store.scheduleProgram)
            DaySummary(daySlots: schedule.slots(for: day), program: store.scheduleProgram)
            Button("Copier \(day.name.lowercased()) vers…", systemImage: "doc.on.doc") { showCopy = true }
                .buttonStyle(.bordered)
            if store.scheduleProgram == .temperature {
                PresetsCard(store: store)
            } else {
                Text("Le poêle est en mode manuel : ces horaires règlent sa puissance. Le mode automatique a sa propre programmation, par températures.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !store.isOn(.chrono) {
                Label("La programmation horaire est désactivée sur le poêle.", systemImage: "info.circle")
                    .font(.footnote)
                Button("Activer la programmation") { Task { await store.set(.chrono, on: true) } }
                    .disabled(!store.canControl)
            }
            if let error = store.errorMessage {
                ErrorBanner(message: error, dismiss: store.dismissError)
            }
        }
        .padding(16)
        .sheet(isPresented: $showCopy) {
            CopyDaysView(source: day) { targets in
                var updated = schedule
                updated.copy(day, to: targets)
                store.updateSchedule(updated)
            }
        }
    }

    private var sendButton: some View {
        Button {
            Task { await store.sendSchedule() }
        } label: {
            Text(store.isBusy ? "Envoi…" : store.isScheduleDirty ? "Envoyer au poêle" : "Programmation à jour")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 36)
        }
        .buttonStyle(.borderedProminent)
        .disabled(!store.isScheduleDirty || !store.canControl || store.isBusy)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private static var today: ChronoDay {
        // Calendar weekdays start on Sunday = 1, the stove's week on Monday = 0.
        let weekday = Calendar.gregorianLocal.component(.weekday, from: Date())
        return ChronoDay(rawValue: (weekday + 5) % 7) ?? .monday
    }
}
