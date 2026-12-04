import XCTest

@testable import EvoControl

final class WheelTests: XCTestCase {
    private func drag(_ positions: Double...) -> Set<Int> {
        var paint = WheelPaint(position: positions[0])
        for position in positions.dropFirst() { paint.move(to: position) }
        return paint.slots
    }

    func testDraggingFromSixToNinePaintsExactlyThoseHours() {
        XCTAssertEqual(drag(12.1, 15, 17.9), Set(12..<18))
    }

    func testDraggingBackwardsPaintsTheSameRange() {
        XCTAssertEqual(drag(18, 15, 12), Set(12..<18))
    }

    func testATapPaintsTheSlotUnderTheFinger() {
        XCTAssertEqual(drag(16.7), [16])
        XCTAssertEqual(drag(47.9), [47])
    }

    func testDraggingAcrossMidnightWraps() {
        XCTAssertEqual(drag(46, 47.5, 0.5, 2), [46, 47, 0, 1])
    }

    func testALongDragCanCoverMoreThanHalfTheDayButNotMoreThanIt() {
        XCTAssertEqual(drag(0, 20, 36), Set(0..<36))
        XCTAssertEqual(drag(0, 20, 40, 8, 20), Set(0..<48))
    }

    func testPositionsAreClockwiseFromTheTop() {
        let center = CGPoint(x: 100, y: 100)
        XCTAssertEqual(WheelGeometry.position(of: CGPoint(x: 100, y: 0), center: center), 0, accuracy: 0.001)
        XCTAssertEqual(WheelGeometry.position(of: CGPoint(x: 200, y: 100), center: center), 12, accuracy: 0.001)
        XCTAssertEqual(WheelGeometry.position(of: CGPoint(x: 0, y: 100), center: center), 36, accuracy: 0.001)
        XCTAssertTrue(WheelGeometry.isOnRing(CGPoint(x: 100, y: 10), center: center, outerRadius: 100, thickness: 30))
        XCTAssertFalse(WheelGeometry.isOnRing(center, center: center, outerRadius: 100, thickness: 30))
    }

    func testRangesListHeatingPeriodsOnly() {
        var day = [ChronoSlot](repeating: .off, count: 48)
        for index in 12..<18 { day[index] = .comfort }
        for index in 44..<48 { day[index] = .economy }
        let ranges = ScheduleRange.ranges(in: day)
        XCTAssertEqual(ranges.map(\.label), ["06:00 – 09:00", "22:00 – 24:00"])
        XCTAssertEqual(ranges.map(\.slot), [.comfort, .economy])
        XCTAssertTrue(ScheduleRange.ranges(in: Array(repeating: .off, count: 48)).isEmpty)
    }
}
