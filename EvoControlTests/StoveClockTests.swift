import XCTest

@testable import EvoControl

final class StoveClockTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }
    private let friday = StoveClock(year: 2026, month: 12, day: 4, hour: 23, minute: 5, second: 9, weekday: 5)

    func testDateRoundTripKeepsFieldsAndSundayBasedWeekday() throws {
        let date = try XCTUnwrap(friday.date(calendar: calendar))
        XCTAssertEqual(StoveClock(date: date, calendar: calendar), friday)
    }

    func testDecodesTheEightRegisterBytes() {
        XCTAssertEqual(StoveClock(bytes: [12, 4, 0x07, 0xEA, 5, 23, 5, 9]), friday)
        XCTAssertNil(StoveClock(bytes: [12, 4]))
    }

    func testSyncIsOnlyNeededWhenTheClockIsWrong() throws {
        let now = try XCTUnwrap(friday.date(calendar: calendar))
        XCTAssertFalse(friday.needsSync(now: now.addingTimeInterval(60), calendar: calendar))
        XCTAssertTrue(friday.needsSync(now: now.addingTimeInterval(600), calendar: calendar))

        var wrongWeekday = friday
        wrongWeekday.weekday = 1
        XCTAssertTrue(wrongWeekday.needsSync(now: now, calendar: calendar))

        var invalid = friday
        invalid.month = 0
        XCTAssertTrue(invalid.needsSync(now: now, calendar: calendar))
    }

    @MainActor
    func testSerialQueueRunsOperationsInOrder() async throws {
        let queue = AsyncSerialQueue()
        var events: [Int] = []
        let first = Task {
            try await queue.run {
                try await Task.sleep(for: .milliseconds(50))
                events.append(1)
            }
        }
        await Task.yield()
        try await queue.run { events.append(2) }
        try await first.value
        XCTAssertEqual(events, [1, 2])
    }
}
