import SwiftUI

/// Warm, stove-themed palette; every colour has a light and a dark variant.
enum Theme {
    static let ember = Color("Ember")
    static let emberLight = Color("EmberLight")
    static let eco = Color("Eco")
    static let cardFill = Color("CardFill")
    static let track = Color("Track")

    static let background = LinearGradient(
        colors: [Color("BackgroundTop"), Color("BackgroundBottom")], startPoint: .top, endPoint: .bottom
    )

    static func color(for slot: ChronoSlot) -> Color {
        switch slot {
        case .off: track
        case .economy: eco
        case .comfort: ember
        }
    }
}
