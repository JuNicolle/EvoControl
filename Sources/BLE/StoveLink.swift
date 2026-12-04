import Foundation

enum ConnectionState: Equatable, Sendable {
    case idle, scanning, connecting, ready, disconnected
    case failed(String)
}

/// Something that can exchange one Modbus command with a stove.
@MainActor
protocol StoveLink: AnyObject {
    /// Sends a command and returns the decoded response (address, function, data).
    func exchange(_ command: EdilkaminRegisters.Command) async throws -> [UInt8]
}

/// A link that also manages its own connection.
@MainActor
protocol StoveConnection: StoveLink {
    var state: ConnectionState { get }
    var onStateChange: ((ConnectionState) -> Void)? { get set }
    /// Recent exchanges, most recent first, for troubleshooting.
    var exchangeLog: [String] { get }
    /// Connects and keeps reconnecting until `disconnect()` is called. Idempotent.
    func connect()
    func disconnect()
}
