import AppIntents

struct TurnOffStoveIntent: AppIntent {
    static let title: LocalizedStringResource = "Éteindre le poêle"
    static let description = IntentDescription("Éteint le poêle en Bluetooth.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let changed = try await StoveStore.shared.setPowerFromShortcut(on: false)
        return .result(dialog: changed ? "Le poêle s'éteint." : "Le poêle est déjà éteint.")
    }
}
