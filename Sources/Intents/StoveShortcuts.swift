import AppIntents

/// Phrases Siri understands without any setup. `applicationName` is "Poêle".
struct StoveShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TurnOnStoveIntent(),
            phrases: ["Allume le \(.applicationName)", "Allumer le \(.applicationName)"],
            shortTitle: "Allumer", systemImageName: "flame.fill")
        AppShortcut(
            intent: TurnOffStoveIntent(),
            phrases: ["Éteins le \(.applicationName)", "Éteindre le \(.applicationName)"],
            shortTitle: "Éteindre", systemImageName: "power")
    }
}
