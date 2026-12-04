import Foundation

/// The stove's real-time clock, which drives the weekly schedule. Eight bytes at
/// register 0x0316: month, day, year (big-endian), minute, hour, day of week
/// (0 = Sunday), second — the layout the official app reads and writes.
struct StoveClock: Equatable, Sendable {
    var year: Int
    var month: Int
    var day: Int
    var hour: Int
    var minute: Int
    var second: Int
    /// 0 = Sunday ... 6 = Saturday.
    var weekday: Int

    init(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int, weekday: Int) {
        self.year = year
        self.month = month
        self.day = day
        self.hour = hour
        self.minute = minute
        self.second = second
        self.weekday = weekday
    }

    init(date: Date, calendar: Calendar = .gregorianLocal) {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: date)
        self.init(
            year: parts.year!, month: parts.month!, day: parts.day!,
            hour: parts.hour!, minute: parts.minute!, second: parts.second!,
            weekday: parts.weekday! - 1
        )
    }

    init?(bytes: [UInt8]) {
        guard bytes.count >= 8 else { return nil }
        self.init(
            year: Int(bytes[2]) << 8 | Int(bytes[3]), month: Int(bytes[0]), day: Int(bytes[1]),
            hour: Int(bytes[5]), minute: Int(bytes[4]), second: Int(bytes[7]), weekday: Int(bytes[6])
        )
    }

    /// The five registers the official app writes: the eight clock bytes followed by
    /// the constant 0x0100.
    var writePayload: [UInt8] {
        [
            UInt8(clamping: month), UInt8(clamping: day),
            UInt8((year >> 8) & 0xFF), UInt8(year & 0xFF),
            UInt8(clamping: minute), UInt8(clamping: hour),
            UInt8(clamping: weekday), UInt8(clamping: second),
            0x01, 0x00,
        ]
    }

    func date(calendar: Calendar = .gregorianLocal) -> Date? {
        let components = DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute, second: second
        )
        guard components.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: components)
    }

    /// Whether the stove clock should be rewritten: unreadable, wrong weekday, or more
    /// than `tolerance` seconds away from `now`.
    func needsSync(now: Date, calendar: Calendar = .gregorianLocal, tolerance: TimeInterval = 90) -> Bool {
        guard let date = date(calendar: calendar) else { return true }
        if weekday != calendar.component(.weekday, from: date) - 1 { return true }
        return abs(date.timeIntervalSince(now)) > tolerance
    }
}

extension Calendar {
    /// Gregorian in the phone's time zone, whatever calendar the user displays.
    static var gregorianLocal: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
}
