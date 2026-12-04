import Foundation

/// A day of the week, in the order of the stove's weekly grid: Monday is day 0
/// (confirmed from the official app, whose day buttons index the grid that way).
enum ChronoDay: Int, CaseIterable, Sendable, Codable {
    case monday, tuesday, wednesday, thursday, friday, saturday, sunday
}

/// The state of one 30-minute slot, packed on 2 bits. Values taken from the official
/// app: 0 = off, 1 = the low setting, 2 = the high setting. In automatic mode the two
/// settings are the Économie/Confort temperatures; in manual mode they are power
/// levels P1/P5 (see `ChronoProgram`).
enum ChronoSlot: Int, Sendable, Codable {
    case off = 0
    case economy = 1
    case comfort = 2

    init(rawBits: UInt8) {
        self = ChronoSlot(rawValue: Int(rawBits & 0b11)) ?? .off  // 3 is never written by the official app
    }
}

/// The stove stores two independent weekly programs and follows the one matching its
/// current mode.
enum ChronoProgram: Sendable, Codable {
    /// Used while the stove is in automatic mode: slots pick a preset temperature.
    case temperature
    /// Used while the stove is in manual mode: slots pick a power level.
    case power

    init(automaticMode: Bool) { self = automaticMode ? .temperature : .power }

    var register: UInt16 {
        switch self {
        case .temperature: 0x04CE
        case .power: 0x04F8
        }
    }
}

/// The full weekly schedule: 7 days × 48 half-hour slots (00:00–23:30).
struct ChronoSchedule: Equatable, Sendable, Codable {
    static let slotsPerDay = 48
    static let totalSlots = 7 * slotsPerDay
    static let slotsPerRegister = 8
    static let registerCount: UInt16 = 42
    /// 2 bits per slot, 4 slots per byte.
    static let payloadByteCount = totalSlots / 4

    /// All slots, Monday 00:00 first.
    private var slots: [ChronoSlot] = Array(repeating: .off, count: totalSlots)

    init() {}

    subscript(day: ChronoDay, slot slotIndex: Int) -> ChronoSlot {
        get { slots[index(day, slotIndex)] }
        set { slots[index(day, slotIndex)] = newValue }
    }

    func slots(for day: ChronoDay) -> [ChronoSlot] {
        let start = index(day, 0)
        return Array(slots[start..<(start + Self.slotsPerDay)])
    }

    mutating func setSlots(_ daySlots: [ChronoSlot], for day: ChronoDay) {
        precondition(daySlots.count == Self.slotsPerDay)
        let start = index(day, 0)
        slots.replaceSubrange(start..<(start + Self.slotsPerDay), with: daySlots)
    }

    /// Replaces each target day with `source`'s slots.
    mutating func copy(_ source: ChronoDay, to targets: Set<ChronoDay>) {
        let daySlots = slots(for: source)
        for target in targets { setSlots(daySlots, for: target) }
    }

    /// The 84 bytes of the stove's 42 registers: register `k` holds slots `8k ..< 8k+8`,
    /// slot `8k+j` in bits `2j...2j+1` of the 16-bit value, sent high byte first.
    func encoded() -> [UInt8] {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(Self.payloadByteCount)
        for start in stride(from: 0, to: Self.totalSlots, by: Self.slotsPerRegister) {
            var register: UInt16 = 0
            for offset in 0..<Self.slotsPerRegister {
                register |= UInt16(slots[start + offset].rawValue) << (offset * 2)
            }
            bytes.append(UInt8(register >> 8))
            bytes.append(UInt8(register & 0xFF))
        }
        return bytes
    }

    /// Inverse of `encoded()`.
    static func decoded(fromPayload bytes: [UInt8]) -> ChronoSchedule {
        precondition(bytes.count == payloadByteCount)
        var schedule = ChronoSchedule()
        for registerIndex in 0..<Int(registerCount) {
            let register = UInt16(bytes[2 * registerIndex]) << 8 | UInt16(bytes[2 * registerIndex + 1])
            for offset in 0..<slotsPerRegister {
                schedule.slots[registerIndex * slotsPerRegister + offset] =
                    ChronoSlot(rawBits: UInt8((register >> (offset * 2)) & 0b11))
            }
        }
        return schedule
    }

    private func index(_ day: ChronoDay, _ slot: Int) -> Int {
        precondition((0..<Self.slotsPerDay).contains(slot))
        return day.rawValue * Self.slotsPerDay + slot
    }
}
