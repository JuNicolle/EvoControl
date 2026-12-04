import XCTest

@testable import EvoControl

final class ChronoScheduleTests: XCTestCase {
    func testEncodedPayloadHasExpectedByteCount() {
        XCTAssertEqual(ChronoSchedule().encoded().count, 84)
    }

    func testRoundTripOfEmptySchedule() {
        assertRoundTrip(ChronoSchedule())
    }

    func testRoundTripOfFullComfortSchedule() {
        var schedule = ChronoSchedule()
        for day in ChronoDay.allCases {
            schedule.setSlots(Array(repeating: .comfort, count: ChronoSchedule.slotsPerDay), for: day)
        }
        assertRoundTrip(schedule)
    }

    func testRoundTripOfFullEconomySchedule() {
        var schedule = ChronoSchedule()
        for day in ChronoDay.allCases {
            schedule.setSlots(Array(repeating: .economy, count: ChronoSchedule.slotsPerDay), for: day)
        }
        assertRoundTrip(schedule)
    }

    func testRoundTripOfAlternatingSchedule() {
        var schedule = ChronoSchedule()
        for day in ChronoDay.allCases {
            let slots = (0..<ChronoSchedule.slotsPerDay).map { $0 % 2 == 0 ? ChronoSlot.economy : ChronoSlot.comfort }
            schedule.setSlots(slots, for: day)
        }
        assertRoundTrip(schedule)
    }

    func testRoundTripOfSingleNonOffSlot() {
        var schedule = ChronoSchedule()
        schedule[.monday, slot: 16] = .comfort  // 08:00

        assertRoundTrip(schedule)
        XCTAssertEqual(schedule[.monday, slot: 16], .comfort)
        XCTAssertEqual(schedule[.tuesday, slot: 16], .off)
        XCTAssertEqual(schedule[.monday, slot: 15], .off)
        XCTAssertEqual(schedule[.monday, slot: 17], .off)
    }

    func testEncodeThenDecodePreservesEverySlotIndependently() {
        var schedule = ChronoSchedule()
        var counter = 0
        for day in ChronoDay.allCases {
            var slots: [ChronoSlot] = []
            for _ in 0..<ChronoSchedule.slotsPerDay {
                slots.append(ChronoSlot(rawBits: UInt8(counter % 3)))
                counter += 1
            }
            schedule.setSlots(slots, for: day)
        }
        assertRoundTrip(schedule)
    }

    func testSlotValuesMatchTheOfficialApp() {
        XCTAssertEqual(ChronoSlot(rawBits: 0), .off)
        XCTAssertEqual(ChronoSlot(rawBits: 1), .economy)
        XCTAssertEqual(ChronoSlot(rawBits: 2), .comfort)
        XCTAssertEqual(ChronoSlot(rawBits: 3), .off)
    }

    // Reference vectors produced by replaying the official app's encoding algorithm.

    func testMondayEightOClockLandsInTheSixthByte() {
        var schedule = ChronoSchedule()
        schedule[.monday, slot: 16] = .comfort
        var expected = [UInt8](repeating: 0, count: 84)
        expected[5] = 0x02
        XCTAssertEqual(schedule.encoded(), expected)
    }

    func testRepeatingPatternMatchesReferenceBytes() {
        var schedule = ChronoSchedule()
        for day in ChronoDay.allCases {
            schedule.setSlots((0..<48).map { ChronoSlot(rawValue: $0 % 3)! }, for: day)
        }
        XCTAssertEqual(
            Array(schedule.encoded().prefix(12)),
            [73, 36, 36, 146, 146, 73, 73, 36, 36, 146, 146, 73]
        )
    }

    func testCopyReplacesOnlyTheTargetDays() {
        var schedule = ChronoSchedule()
        schedule[.monday, slot: 12] = .comfort
        schedule[.sunday, slot: 0] = .economy
        schedule.copy(.monday, to: [.tuesday, .friday])
        XCTAssertEqual(schedule.slots(for: .tuesday), schedule.slots(for: .monday))
        XCTAssertEqual(schedule.slots(for: .friday), schedule.slots(for: .monday))
        XCTAssertEqual(schedule[.wednesday, slot: 12], .off)
        XCTAssertEqual(schedule[.sunday, slot: 0], .economy)
    }

    private func assertRoundTrip(_ schedule: ChronoSchedule, file: StaticString = #filePath, line: UInt = #line) {
        let encoded = schedule.encoded()
        XCTAssertEqual(encoded.count, 84, file: file, line: line)
        let decoded = ChronoSchedule.decoded(fromPayload: encoded)
        XCTAssertEqual(decoded, schedule, file: file, line: line)
        XCTAssertEqual(decoded.encoded(), encoded, file: file, line: line)
    }
}
