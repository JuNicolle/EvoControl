import SwiftUI

/// The alarms recorded by the stove itself, most recent first.
struct AlarmHistoryView: View {
    let store: StoveStore

    var body: some View {
        List {
            if let error = store.alarmHistoryError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            }
            if let history = store.alarmHistory {
                if history.isEmpty {
                    Text("Aucune alarme enregistrée par le poêle.")
                        .foregroundStyle(.secondary)
                } else {
                    Section {
                        ForEach(history) { record in
                            DisclosureGroup {
                                AlarmAdvice(alarm: record.alarm)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(record.alarm.label) · \(record.alarm.title)")
                                    Text(record.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } footer: {
                        Text("Les dates sont celles de l'horloge du poêle au moment de l'alarme.")
                    }
                }
            } else if !store.canControl {
                Text("Connectez-vous au poêle pour lire son historique.")
                    .foregroundStyle(.secondary)
            } else if store.alarmHistoryError == nil {
                ProgressView("Lecture de l'historique…")
            }
        }
        .navigationTitle("Historique des alarmes")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: store.canControl) { await store.loadAlarmHistory() }
        .refreshable { await store.loadAlarmHistory() }
    }
}
