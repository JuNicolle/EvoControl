import SwiftUI

struct SettingsView: View {
    let store: StoveStore

    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.appearance) private var appearance: Appearance = .system
    @AppStorage(PreferenceKey.haptics) private var haptics = true
    @AppStorage(PreferenceKey.scheduleReminder) private var scheduleReminder = true
    @AppStorage(PreferenceKey.alarmNotice) private var alarmNotice = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Apparence") {
                    Picker("Thème", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("Retours haptiques", isOn: $haptics)
                }

                Section {
                    Toggle("Rappel avant l'allumage programmé", isOn: $scheduleReminder)
                        .onChange(of: scheduleReminder) { Task { await store.updateReminders() } }
                    Toggle("Alerte en cas d'alarme", isOn: $alarmNotice)
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("Le rappel prévient 1 h avant chaque allumage de la programmation ; il est mis à jour à chaque connexion au poêle. L'alerte d'alarme n'arrive que si l'app est ouverte près du poêle : le Bluetooth est libéré quand vous la quittez.")
                }

                Section {
                    LabeledContent("Heure du poêle", value: clockText)
                    Button("Mettre le poêle à l'heure") { Task { await store.setClockNow() } }
                        .disabled(!store.canControl)
                } header: {
                    Text("Horloge")
                } footer: {
                    Text("Lue à la connexion, et corrigée automatiquement si elle est fausse : la programmation horaire en dépend.")
                }

                Section {
                    if store.userDisconnected {
                        Button("Se connecter", action: store.reconnect)
                    } else {
                        Button("Déconnecter", role: .destructive, action: store.disconnectByUser)
                    }
                } header: {
                    Text("Connexion")
                } footer: {
                    Text("La connexion est automatique à l'ouverture et libérée quand vous quittez l'app.")
                }

                Section {
                    NavigationLink("Historique des alarmes") {
                        AlarmHistoryView(store: store)
                    }
                    NavigationLink("Journal Bluetooth") {
                        DiagnosticView(log: store.exchangeLog)
                    }
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
        }
        .tint(Theme.ember)
    }

    private var clockText: String {
        guard let clock = store.stoveClock, clock.date() != nil else { return "Inconnue" }
        let day = ChronoDay(rawValue: (clock.weekday + 6) % 7)?.shortName ?? ""
        return "\(day) \(String(format: "%02d/%02d %02d:%02d", clock.day, clock.month, clock.hour, clock.minute))"
    }
}
