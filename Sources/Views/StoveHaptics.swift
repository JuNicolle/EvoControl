import SwiftUI

private struct StoveHaptics: ViewModifier {
    let feedback: Feedback?
    @AppStorage(PreferenceKey.haptics) private var enabled = true

    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: feedback) { _, new in
            guard enabled, let new else { return nil }
            return switch new.kind {
            case .success: .success
            case .error: .error
            case .connected: .impact(weight: .light)
            case .powerOn: .impact(weight: .heavy)
            case .powerOff: .impact(weight: .medium)
            }
        }
    }
}

private struct SelectionHaptic<Value: Equatable>: ViewModifier {
    let value: Value
    @AppStorage(PreferenceKey.haptics) private var enabled = true

    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: value) { _, _ in enabled ? .selection : nil }
    }
}

extension View {
    /// Haptics for the outcome of commands and connection changes.
    func stoveHaptics(_ feedback: Feedback?) -> some View {
        modifier(StoveHaptics(feedback: feedback))
    }

    /// A light tick each time a value chosen by the user changes.
    func selectionHaptic<Value: Equatable>(_ value: Value) -> some View {
        modifier(SelectionHaptic(value: value))
    }
}
