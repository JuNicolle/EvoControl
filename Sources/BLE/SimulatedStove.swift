import Foundation

/// An in-memory stove answering the same register protocol. Used by the preview mode
/// (the Simulator has no Bluetooth) and by the tests.
@MainActor
final class SimulatedStove: StoveConnection {
    private(set) var state: ConnectionState = .idle {
        didSet { if state != oldValue { onStateChange?(state) } }
    }
    var onStateChange: ((ConnectionState) -> Void)?
    private(set) var exchangeLog: [String] = []

    var registers: [UInt16: UInt16] = [
        0x031C: 0x0001, 0x02E9: 214, 0x0525: 210, 0x0529: 0x0303, 0x0523: 0x0001, 0x052B: 0,
        0x0522: 0x0000, 0x04CC: 160, 0x04CD: 200, 0x02E6: 0, 0x02F4: 0, 0x02F5: 0,
        0x0548: 0x0002, 0x052A: 0x0006,
    ]
    /// Every command received, oldest first.
    private(set) var commands: [[UInt8]] = []
    /// When set, the next exchange throws it.
    var nextError: StoveBLEError?

    init() {
        var schedule = ChronoSchedule()
        for day in ChronoDay.allCases {
            for slot in 12..<17 { schedule[day, slot: slot] = .comfort }
            for slot in 34..<44 { schedule[day, slot: slot] = .comfort }
            for slot in 44..<46 { schedule[day, slot: slot] = .economy }
        }
        for program in [ChronoProgram.temperature, .power] {
            store(schedule.encoded(), from: program.register)
        }
        store(StoveClock(date: Date()).writePayload, from: 0x0316)
        storeAlarmLog([(3, Date(timeIntervalSinceNow: -40 * 86_400)), (4, Date(timeIntervalSinceNow: -3 * 86_400))])
    }

    /// Fills the alarm log, oldest first.
    func storeAlarmLog(_ entries: [(code: UInt8, date: Date)]) {
        registers[0x033A] = UInt16(entries.count)
        for (index, entry) in entries.enumerated() {
            let seconds = UInt32(entry.date.timeIntervalSince1970)
            let first = 0x033C + UInt16(index * AlarmHistory.registersPerEntry)
            registers[first] = UInt16(seconds & 0xFFFF)
            registers[first + 1] = UInt16(seconds >> 16)
            registers[first + 2] = UInt16(entry.code)
        }
    }

    func connect() { state = .ready }
    func disconnect() { state = .disconnected }

    /// Drops the link as if the stove went out of range.
    func loseConnection() { state = .disconnected }

    func exchange(_ command: EdilkaminRegisters.Command) async throws -> [UInt8] {
        guard state == .ready else { throw StoveBLEError.notConnected }
        if let error = nextError {
            nextError = nil
            throw error
        }
        let bytes = command.bytes
        commands.append(bytes)
        let register = UInt16(bytes[2]) << 8 | UInt16(bytes[3])
        let argument = UInt16(bytes[4]) << 8 | UInt16(bytes[5])
        switch bytes[1] {
        case 3:
            var data: [UInt8] = []
            for offset in 0..<argument {
                let value = registers[register + offset] ?? 0
                data += [UInt8(value >> 8), UInt8(value & 0xFF)]
            }
            return [1, 3, UInt8(data.count)] + data
        case 6:
            registers[register] = argument
            return Array(bytes.prefix(6))
        default:
            store(Array(bytes.dropFirst(7)), from: register)
            return Array(bytes.prefix(6))
        }
    }

    private func store(_ data: [UInt8], from register: UInt16) {
        for index in stride(from: 0, to: data.count - 1, by: 2) {
            registers[register + UInt16(index / 2)] = UInt16(data[index]) << 8 | UInt16(data[index + 1])
        }
    }
}
