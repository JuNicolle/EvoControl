/// An on/off control, applied as soon as it is tapped.
enum StoveToggle: Hashable, Sendable {
    case power, automatic, relax, chrono

    func value(in state: StoveState) -> Bool {
        switch self {
        case .power: state.isOn
        case .automatic: state.automaticMode
        case .relax: state.relaxMode
        case .chrono: state.isChronoOn
        }
    }

    @MainActor
    func send(_ on: Bool, with client: StoveClient) async throws {
        switch self {
        case .power: try await client.setPower(on: on)
        case .automatic: try await client.setAutomaticMode(on: on)
        case .relax: try await client.setRelaxMode(on: on)
        case .chrono: try await client.setChronoOn(on)
        }
    }
}
