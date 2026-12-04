import Foundation

extension StoveStore {
    /// Switches the stove for a Siri/Shortcuts request: connects, waits until the stove
    /// has been read, then acts. Returns false when it already was in that state.
    func setPowerFromShortcut(on: Bool, timeout: Duration = .seconds(20)) async throws -> Bool {
        if isPreview { stopPreview() }
        reconnect()
        activate()
        let deadline = ContinuousClock.now + timeout
        while !canControl {
            guard ContinuousClock.now < deadline else {
                throw StoveBLEError.rejected("Poêle introuvable. Approchez l'iPhone et réessayez.")
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        guard isOn(.power) != on else { return false }
        guard await set(.power, on: on) else {
            throw StoveBLEError.rejected(errorMessage ?? "La commande a échoué.")
        }
        return true
    }
}
