import Foundation

/// A numeric setting the user adjusts freely; it is sent once they stop touching it.
enum StoveSetting: Hashable, Sendable {
    case target, power, fan1, fan2, fan3, economyPreset, comfortPreset

    var range: ClosedRange<Double> {
        switch self {
        case .target, .economyPreset, .comfortPreset: 5...35
        case .power: 1...5
        case .fan1, .fan2, .fan3: 1...6  // 6 = automatic
        }
    }

    var step: Double {
        switch self {
        case .target, .economyPreset, .comfortPreset: 0.5
        default: 1
        }
    }

    func value(in state: StoveState) -> Double? {
        let raw: Double? =
            switch self {
            case .target: state.target
            case .power: Double(state.powerLevel)
            case .fan1: Double(state.fan1Speed)
            case .fan2: state.fan2Speed.map(Double.init)
            case .fan3: state.fan3Speed.map(Double.init)
            case .economyPreset: state.chronoEconomyPreset
            case .comfortPreset: state.chronoComfortPreset
            }
        return raw.map(clamped)
    }

    func clamped(_ value: Double) -> Double {
        let stepped = (value / step).rounded() * step
        return min(max(stepped, range.lowerBound), range.upperBound)
    }

    @MainActor
    func send(_ value: Double, with client: StoveClient) async throws {
        switch self {
        case .target: try await client.setTargetTemperature(celsius: value)
        case .power: try await client.setPowerLevel(Int(value))
        case .fan1: try await client.setFanSpeed(Int(value), fan: 1)
        case .fan2: try await client.setFanSpeed(Int(value), fan: 2)
        case .fan3: try await client.setFanSpeed(Int(value), fan: 3)
        case .economyPreset: try await client.setChronoEconomyPreset(celsius: value)
        case .comfortPreset: try await client.setChronoComfortPreset(celsius: value)
        }
    }
}
