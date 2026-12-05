import Foundation

/// Stove operations expressed as register exchanges over any `StoveLink`.
///
/// Several operations are read-modify-write sequences: callers must not interleave
/// them (see `StoveStore`, which runs one operation at a time).
@MainActor
struct StoveClient {
    let link: any StoveLink

    // MARK: - Exchanges

    @discardableResult
    private func send(_ command: EdilkaminRegisters.Command) async throws -> [UInt8] {
        let response = try await link.exchange(command)
        guard response.count >= 3 else { throw StoveBLEError.unexpectedResponse }
        // A Modbus exception echoes the function code with its high bit set. Write
        // acknowledgements are not checked further, to stay tolerant of the firmware.
        if response[1] & 0x80 != 0 { throw StoveBLEError.modbusException(response[2]) }
        return response
    }

    private func readData(_ command: EdilkaminRegisters.Command) async throws -> [UInt8] {
        let response = try await send(command)
        let expected = (Int(command.bytes[4]) << 8 | Int(command.bytes[5])) * 2
        // Rejects a late answer to another command (not a read, or too short).
        guard let data = EdilkaminRegisters.dataBytes(fromReadResponse: response), data.count >= expected else {
            throw StoveBLEError.unexpectedResponse
        }
        return Array(data.prefix(expected))
    }

    private func readRegister(_ command: EdilkaminRegisters.Command) async throws -> UInt16 {
        let data = try await readData(command)
        return UInt16(data[0]) << 8 | UInt16(data[1])
    }

    // MARK: - State

    func readState() async throws -> StoveState {
        let onOff = try await readRegister(EdilkaminRegisters.readOnOffRegister)
        let ambient = try await readRegister(EdilkaminRegisters.readMainAmbientTemperature)
        let target = try await readRegister(EdilkaminRegisters.readTargetTemperature)
        let power = try await readRegister(EdilkaminRegisters.readPowerLevel)
        let automatic = try await readRegister(EdilkaminRegisters.readAutomaticMode)
        let relax = try await readRegister(EdilkaminRegisters.readRelaxMode)
        let chronoOnOff = try await readRegister(EdilkaminRegisters.readChronoOnOff)
        let chronoEconomy = try await readRegister(EdilkaminRegisters.readChronoEconomyPreset)
        let chronoComfort = try await readRegister(EdilkaminRegisters.readChronoComfortPreset)
        let alarm = try await readRegister(EdilkaminRegisters.readAlarmCode)
        let warnings = try await readData(EdilkaminRegisters.readWarningFlags)
        let fans = EdilkaminRegisters.FanConfiguration(
            rawLowByte: UInt8(try await readRegister(EdilkaminRegisters.readFanConfiguration) & 0xFF)
        )
        var fan2: Int?
        var fan3: Int?
        if fans.hasFan2 || fans.hasFan3 {
            let fan23 = try await readRegister(EdilkaminRegisters.readFan23)
            if fans.hasFan2 { fan2 = Int(fan23 & 0x00FF) }
            if fans.hasFan3 { fan3 = Int(fan23 >> 8) }
        }
        // Temperatures are tenths of a degree. Pellet reserve is bit 2 of the second
        // warning byte (community-documented).
        return StoveState(
            isOn: onOff & 0x0001 != 0,
            ambient: Double(ambient) / 10,
            target: Double(target) / 10,
            powerLevel: Int(power & 0x00FF),
            automaticMode: EdilkaminRegisters.isAutomaticMode(registerValue: automatic),
            relaxMode: relax != 0,
            fan1Speed: Int(power >> 8),
            fan2Speed: fan2,
            fan3Speed: fan3,
            pelletReserve: (warnings[1] >> 2) & 1 != 0,
            isChronoOn: chronoOnOff & 0x0001 != 0,
            chronoEconomyPreset: Double(chronoEconomy) / 10,
            chronoComfortPreset: Double(chronoComfort) / 10,
            alarmCode: UInt8(alarm >> 8)
        )
    }

    // MARK: - Commands

    func setPower(on: Bool) async throws {
        let current = try await readRegister(EdilkaminRegisters.readOnOffRegister)
        try await send(EdilkaminRegisters.writeOnOffRegister(preservingOtherBitsAs: current, on: on))
    }

    func setTargetTemperature(celsius: Double) async throws {
        try await send(EdilkaminRegisters.writeTargetTemperature(celsius: celsius))
    }

    func setPowerLevel(_ level: Int) async throws {
        try await requireManualMode()
        let current = try await readRegister(EdilkaminRegisters.readPowerLevel)
        try await send(EdilkaminRegisters.writePowerLevel(level, preservingFanByteOf: current))
    }

    func setFanSpeed(_ speed: Int, fan: Int) async throws {
        try await requireManualMode()
        switch fan {
        case 1:
            let current = try await readRegister(EdilkaminRegisters.readPowerLevel)
            try await send(EdilkaminRegisters.writeFan1Speed(speed, preservingPowerByteOf: current))
        case 2:
            let current = try await readRegister(EdilkaminRegisters.readFan23)
            try await send(EdilkaminRegisters.writeFan2Speed(speed, preservingFan3ByteOf: current))
        default:
            let current = try await readRegister(EdilkaminRegisters.readFan23)
            try await send(EdilkaminRegisters.writeFan3Speed(speed, preservingFan2ByteOf: current))
        }
    }

    /// Power and fan writes only take effect in manual mode with Relax off.
    private func requireManualMode() async throws {
        let automatic = try await readRegister(EdilkaminRegisters.readAutomaticMode)
        guard !EdilkaminRegisters.isAutomaticMode(registerValue: automatic) else {
            throw StoveBLEError.rejected("Passez en mode manuel pour régler la puissance et les ventilateurs.")
        }
        guard try await readRegister(EdilkaminRegisters.readRelaxMode) == 0 else {
            throw StoveBLEError.rejected("Désactivez le mode silence pour régler la puissance et les ventilateurs.")
        }
    }

    func setAutomaticMode(on: Bool) async throws {
        try await send(EdilkaminRegisters.writeAutomaticMode(on: on))
    }

    func setRelaxMode(on: Bool) async throws {
        try await send(EdilkaminRegisters.writeRelaxMode(on: on))
    }

    /// The stove only accepts a reset while reporting an alarm and switched off.
    func acknowledgeAlarm() async throws {
        guard try await readRegister(EdilkaminRegisters.readAlarmCode) >> 8 != 0 else {
            throw StoveBLEError.rejected("Aucune alarme active à acquitter.")
        }
        let current = try await readRegister(EdilkaminRegisters.readOnOffRegister)
        guard current & 0x0001 == 0 else {
            throw StoveBLEError.rejected("Éteignez le poêle avant d'acquitter l'alarme.")
        }
        try await send(EdilkaminRegisters.writeAlarmReset(preservingOtherBitsAs: current))
    }

    /// The stove's alarm log, most recent first.
    func readAlarmHistory() async throws -> [AlarmRecord] {
        let stored = Int(try await readRegister(EdilkaminRegisters.readAlarmCount) & 0xFF)
        let total = min(stored, AlarmHistory.capacity)
        var records: [AlarmRecord] = []
        for first in stride(from: 0, to: total, by: AlarmHistory.entriesPerRead) {
            let count = min(AlarmHistory.entriesPerRead, total - first)
            let data = try await readData(EdilkaminRegisters.readAlarmLog(first: first, count: count))
            records += AlarmHistory.decode(data)
        }
        return AlarmHistory.sorted(records)
    }

    // MARK: - Schedule and clock

    func setChronoOn(_ on: Bool) async throws {
        let current = try await readRegister(EdilkaminRegisters.readChronoOnOff)
        try await send(EdilkaminRegisters.writeChronoOnOff(preservingHighByteOf: current, on: on))
    }

    func setChronoEconomyPreset(celsius: Double) async throws {
        try await send(EdilkaminRegisters.writeChronoEconomyPreset(celsius: celsius))
    }

    func setChronoComfortPreset(celsius: Double) async throws {
        try await send(EdilkaminRegisters.writeChronoComfortPreset(celsius: celsius))
    }

    func readSchedule(_ program: ChronoProgram) async throws -> ChronoSchedule {
        ChronoSchedule.decoded(fromPayload: try await readData(EdilkaminRegisters.readChronoSchedule(program)))
    }

    func writeSchedule(_ schedule: ChronoSchedule, program: ChronoProgram) async throws {
        try await send(EdilkaminRegisters.writeChronoSchedule(program, payload: schedule.encoded()))
    }

    func readClock() async throws -> StoveClock {
        guard let clock = StoveClock(bytes: try await readData(EdilkaminRegisters.readClock)) else {
            throw StoveBLEError.unexpectedResponse
        }
        return clock
    }

    func setClock(_ clock: StoveClock) async throws {
        try await send(EdilkaminRegisters.writeClock(clock))
    }
}
