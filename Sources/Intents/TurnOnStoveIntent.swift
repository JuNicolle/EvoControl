import AppIntents

struct TurnOnStoveIntent: AppIntent {
    static let title: LocalizedStringResource = "Allumer le poêle"
    static let description = IntentDescription("Allume le poêle en Bluetooth, après confirmation.")
    /// Bluetooth needs the app in the foreground.
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // Lighting a fire is never done without an explicit yes, automations included.
        if #available(iOS 18, *) {
            try await requestConfirmation(actionName: .turnOn, dialog: "Allumer le poêle ?")
        } else {
            try await requestConfirmation(
                result: .result(dialog: "Allumer le poêle ?"), confirmationActionName: .turnOn)
        }
        let changed = try await StoveStore.shared.setPowerFromShortcut(on: true)
        return .result(dialog: changed ? "Le poêle s'allume." : "Le poêle est déjà allumé.")
    }
}
