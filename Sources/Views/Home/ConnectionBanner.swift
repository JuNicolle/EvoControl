import SwiftUI

/// Connection progress, shown only when the stove is not usable (or in preview).
struct ConnectionBanner: View {
    let store: StoveStore

    var body: some View {
        if store.isPreview {
            banner("Aperçu sans poêle", systemImage: "eye") {
                Button("Quitter", action: store.stopPreview)
            }
        } else if !store.canControl {
            VStack(alignment: .leading, spacing: 8) {
                banner(title, systemImage: systemImage) {
                    if isWorking {
                        ProgressView()
                    } else {
                        Button(store.userDisconnected ? "Se connecter" : "Réessayer", action: store.reconnect)
                            .buttonStyle(.borderedProminent)
                    }
                }
                #if targetEnvironment(simulator)
                    Button("Aperçu sans poêle", action: store.startPreview)
                        .font(.footnote)
                        .accessibilityIdentifier("previewButton")
                #endif
            }
        }
    }

    private func banner(
        _ title: String, systemImage: String, @ViewBuilder trailing: () -> some View
    ) -> some View {
        HStack(spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.medium))
            Spacer(minLength: 8)
            trailing()
        }
        .card()
    }

    private var isWorking: Bool {
        guard !store.userDisconnected else { return false }
        return switch store.connectionState {
        case .failed: false
        default: true
        }
    }

    private var title: String {
        if store.userDisconnected { return "Déconnecté" }
        return switch store.connectionState {
        case .idle, .scanning: "Recherche du poêle…"
        case .connecting: "Connexion…"
        case .ready: "Lecture du poêle…"
        case .disconnected: "Reconnexion…"
        case .failed(let message): message
        }
    }

    private var systemImage: String {
        if case .failed = store.connectionState { return "exclamationmark.triangle" }
        return "antenna.radiowaves.left.and.right"
    }
}
