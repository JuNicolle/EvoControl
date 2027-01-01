import Foundation

/// A local notification: planned for `fireDate`, or shown at once when it is `nil`.
struct Notice: Equatable, Sendable {
    var id: String
    var title: String
    var body: String
    var fireDate: Date?
}
