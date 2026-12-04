import Foundation

/// An event the interface turns into a haptic.
struct Feedback: Equatable, Sendable {
    enum Kind: Sendable { case success, error, connected, powerOn, powerOff }
    let kind: Kind
    /// Makes two successive events of the same kind distinct.
    let id: Int
}
