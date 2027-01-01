import XCTest

@testable import EvoControl

@MainActor
private final class SpyNotifier: Notifying {
    private(set) var reminders: [[Notice]] = []
    private(set) var posted: [Notice] = []
    func replaceReminders(_ notices: [Notice]) async { reminders.append(notices) }
    func post(_ notice: Notice) async { posted.append(notice) }
}

@MainActor
final class NotificationTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }

    private func date(_ string: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = calendar.timeZone
        return formatter.date(from: string + "+01:00") ?? Date()
    }

    func testStartsAreTheFirstSlotOfEachActiveRun() {
        var schedule = ChronoSchedule()
        // Monday 2027-01-04: 07:00–08:30 and 18:00–19:00. 2027-01-04 is a Monday.
        for slot in 14..<17 { schedule[.monday, slot: slot] = .comfort }
        for slot in 36..<38 { schedule[.monday, slot: slot] = .economy }
        let starts = ScheduleReminder.upcomingStarts(
            in: schedule, after: date("2027-01-03T12:00:00"), calendar: calendar, limit: 4)
        XCTAssertEqual(starts, [date("2027-01-04T07:00:00"), date("2027-01-04T18:00:00"), date("2027-01-11T07:00:00"), date("2027-01-11T18:00:00")])
    }

    func testARunContinuingPastMidnightStartsOnlyOnce() {
        var schedule = ChronoSchedule()
        for slot in 44..<48 { schedule[.sunday, slot: slot] = .comfort }
        for slot in 0..<4 { schedule[.monday, slot: slot] = .comfort }
        let starts = ScheduleReminder.upcomingStarts(
            in: schedule, after: date("2027-01-03T12:00:00"), calendar: calendar, limit: 2)
        XCTAssertEqual(starts, [date("2027-01-03T22:00:00"), date("2027-01-10T22:00:00")])
    }

    func testEmptyAndAlwaysOnSchedulesHaveNoStart() {
        XCTAssertTrue(ScheduleReminder.upcomingStarts(in: ChronoSchedule(), after: Date()).isEmpty)
        var always = ChronoSchedule()
        for day in ChronoDay.allCases { always.setSlots(Array(repeating: .comfort, count: 48), for: day) }
        XCTAssertTrue(ScheduleReminder.upcomingStarts(in: always, after: Date()).isEmpty)
    }

    func testNoticesAreOneHourBeforeAndSkipThosePassed() {
        let now = date("2027-01-04T06:30:00")
        let notices = ScheduleReminder.notices(
            for: [date("2027-01-04T07:00:00"), date("2027-01-04T09:00:00")], now: now, calendar: calendar)
        XCTAssertEqual(notices.count, 1)
        XCTAssertEqual(notices.first?.fireDate, date("2027-01-04T08:00:00"))
    }

    // MARK: - Store

    private func makeStore(_ stove: SimulatedStove, spy: SpyNotifier) -> StoveStore {
        let defaults = UserDefaults(suiteName: "NotificationTests")!
        defaults.removePersistentDomain(forName: "NotificationTests")
        return StoveStore(connection: stove, defaults: defaults, pollInterval: .seconds(60), notifier: spy)
    }

    func testConnectingPlansTheReminders() async {
        let stove = SimulatedStove()
        stove.registers[0x0522] = 1  // Chrono on
        let spy = SpyNotifier()
        let store = makeStore(stove, spy: spy)
        store.activate()
        await store.connectionTask?.value
        XCTAssertEqual(spy.reminders.count, 1)
        XCTAssertFalse(spy.reminders[0].isEmpty)
    }

    func testChronoOffClearsTheReminders() async {
        let stove = SimulatedStove()
        stove.registers[0x0522] = 0
        let spy = SpyNotifier()
        let store = makeStore(stove, spy: spy)
        store.activate()
        await store.connectionTask?.value
        XCTAssertEqual(spy.reminders, [[]])
    }

    func testAnAlarmIsNotifiedOnceThenAgainAfterItClears() async {
        let stove = SimulatedStove()
        stove.registers[0x02E6] = 0x0400
        let spy = SpyNotifier()
        let store = makeStore(stove, spy: spy)
        store.activate()
        await store.connectionTask?.value
        await store.refresh()
        XCTAssertEqual(spy.posted.map(\.id), ["alarm-4"])
        stove.registers[0x02E6] = 0
        await store.refresh()
        stove.registers[0x02E6] = 0x0400
        await store.refresh()
        XCTAssertEqual(spy.posted.count, 2)
    }
}
