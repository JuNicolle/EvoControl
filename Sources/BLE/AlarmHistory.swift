import Foundation

/// One entry of the stove's own alarm log.
struct AlarmRecord: Equatable, Sendable, Identifiable {
    let code: UInt8
    let date: Date

    var id: String { "\(code)-\(date.timeIntervalSince1970)" }
    var alarm: StoveAlarm { StoveAlarm(code: code) }
}

/// Layout of the log, as read by the official app.
enum AlarmHistory {
    static let capacity = 100
    static let registersPerEntry = 4
    /// The official app reads 25 entries at once; fewer keeps each answer in one
    /// Bluetooth packet, like the schedule reads.
    static let entriesPerRead = 8

    /// Decodes whole entries: Unix time (low word first), then the code in the low
    /// byte of the third register. Empty entries are skipped.
    static func decode(_ data: [UInt8]) -> [AlarmRecord] {
        let size = registersPerEntry * 2
        return stride(from: 0, through: data.count - size, by: size).compactMap { start in
            let entry = Array(data[start..<start + size])
            let seconds = [entry[2], entry[3], entry[0], entry[1]].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
            let code = entry[5]
            guard code != 0, seconds != 0 else { return nil }
            return AlarmRecord(code: code, date: Date(timeIntervalSince1970: TimeInterval(seconds)))
        }
    }

    /// Most recent first, without repeated entries.
    static func sorted(_ records: [AlarmRecord]) -> [AlarmRecord] {
        var seen = Set<String>()
        return records.filter { seen.insert($0.id).inserted }.sorted { $0.date > $1.date }
    }
}
