import SwiftUI

private struct CardStyle: ViewModifier {
    let highlight: Color?

    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardFill, in: .rect(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20).strokeBorder(highlight ?? Theme.track)
            }
    }
}

extension View {
    /// The soft container used throughout the app.
    func card(highlight: Color? = nil) -> some View {
        modifier(CardStyle(highlight: highlight))
    }
}
