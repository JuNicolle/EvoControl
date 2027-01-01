import Foundation

/// Finds when the weekly schedule switches the stove on, to warn the user beforehand.
enum ScheduleReminder {
    /// How long before the start the user is warned.
    static let lead: TimeInterval = 3600

    /// The next times (after `now`) at which a run of active slots begins, soonest first.
    /// Looks two weeks ahead, so that each weekly start shows up at least twice.
    static func upcomingStarts(
        in schedule: ChronoSchedule, after now: Date, calendar: Calendar = .current, limit: Int = 8
    ) -> [Date] {
        let isActive = (0..<ChronoSchedule.totalSlots).map { index in
            schedule[ChronoDay(rawValue: index / ChronoSchedule.slotsPerDay)!, slot: index % ChronoSchedule.slotsPerDay] != .off
        }
        var starts: [Date] = []
        let today = calendar.startOfDay(for: now)
        for dayOffset in 0...14 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: day)  // 1 = Sunday
            let chronoDay = (weekday + 5) % 7  // Monday = 0
            for slot in 0..<ChronoSchedule.slotsPerDay {
                let index = chronoDay * ChronoSchedule.slotsPerDay + slot
                let previous = (index + ChronoSchedule.totalSlots - 1) % ChronoSchedule.totalSlots
                guard isActive[index], !isActive[previous],
                    let date = calendar.date(
                        bySettingHour: slot / 2, minute: slot % 2 * 30, second: 0, of: day),
                    date > now
                else { continue }
                starts.append(date)
            }
        }
        return Array(starts.sorted().prefix(limit))
    }

    /// The notifications to plan: those whose warning time has not passed yet.
    static func notices(for starts: [Date], now: Date, calendar: Calendar = .current) -> [Notice] {
        starts.compactMap { start in
            let fire = start.addingTimeInterval(-lead)
            guard fire > now else { return nil }
            let time = start.formatted(.dateTime.hour().minute().locale(Locale(identifier: "fr_FR")))
            return Notice(
                id: "reminder-\(Int(start.timeIntervalSince1970))",
                title: "Le poêle s'allume dans 1 h",
                body: "Allumage programmé à \(time). Désactivez la programmation dans EvoControl si vous n'êtes pas là.",
                fireDate: fire)
        }
    }
}
