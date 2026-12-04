import SwiftUI

struct PowerButton: View {
    let store: StoveStore

    var body: some View {
        let isOn = store.isOn(.power)
        let isSending = store.pendingToggles[.power] != nil
        Button {
            Task { await store.set(.power, on: !isOn) }
        } label: {
            HStack(spacing: 10) {
                if isSending {
                    ProgressView()
                } else {
                    Image(systemName: isOn ? "flame.fill" : "power")
                        .symbolEffect(.bounce, value: isOn)
                }
                Text(title(isOn: isOn, isSending: isSending))
            }
            .font(.headline)
            .foregroundStyle(isOn ? .white : Theme.ember)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isOn ? AnyShapeStyle(Theme.ember.gradient) : AnyShapeStyle(Theme.cardFill), in: .capsule)
            .overlay { Capsule().strokeBorder(Theme.ember.opacity(isOn ? 0 : 0.6), lineWidth: 1.5) }
        }
        .buttonStyle(.plain)
        .disabled(isSending)
        .accessibilityLabel(isOn ? "Éteindre le poêle" : "Allumer le poêle")
    }

    private func title(isOn: Bool, isSending: Bool) -> String {
        if isSending { return isOn ? "Allumage…" : "Extinction…" }
        return isOn ? "Allumé · toucher pour éteindre" : "Éteint · toucher pour allumer"
    }
}
