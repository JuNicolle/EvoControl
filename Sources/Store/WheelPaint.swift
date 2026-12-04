import CoreGraphics
import Foundation

/// Geometry of the 24 h wheel: midnight at the top, clockwise, 48 half-hour slots.
enum WheelGeometry {
    static let slots = ChronoSchedule.slotsPerDay

    /// Position of a point on the wheel, in slots (0 ..< 48).
    static func position(of point: CGPoint, center: CGPoint) -> Double {
        let angle = atan2(point.x - center.x, center.y - point.y)  // 0 at the top, clockwise
        let turns = (angle < 0 ? angle + 2 * .pi : angle) / (2 * .pi)
        return Double(turns) * Double(slots)
    }

    /// Whether a point falls on the ring (with some tolerance for fingers).
    static func isOnRing(_ point: CGPoint, center: CGPoint, outerRadius: CGFloat, thickness: CGFloat) -> Bool {
        let distance = hypot(point.x - center.x, point.y - center.y)
        return distance <= outerRadius + 12 && distance >= outerRadius - thickness - 12
    }

    static func timeLabel(boundary: Int) -> String {
        let minutes = (boundary % slots) * 30
        if boundary == slots { return "24:00" }
        return String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }
}

/// One finger drag on the wheel, from touch down to touch up.
///
/// The painted range goes from the half-hour boundary nearest to where the finger
/// landed to the one nearest to where it is now, so dragging from 6 h to 9 h paints
/// exactly 06:00–09:00. A touch without movement paints the slot under the finger.
struct WheelPaint: Equatable {
    private let start: Double
    private var travelled: Double = 0
    private var last: Double

    init(position: Double) {
        start = position
        last = position
    }

    mutating func move(to position: Double) {
        let count = Double(WheelGeometry.slots)
        var delta = position - last
        // Shortest way round, so that crossing midnight keeps going.
        if delta > count / 2 { delta -= count }
        if delta < -count / 2 { delta += count }
        travelled = min(max(travelled + delta, -count), count)
        last = position
    }

    /// Slot indices to paint, in the same day.
    var slots: Set<Int> {
        let count = WheelGeometry.slots
        let from = Int(start.rounded())
        let to = Int((start + travelled).rounded())
        if from == to || abs(travelled) < 0.25 { return [Int(start) % count] }
        return Set((min(from, to)..<max(from, to)).map { (($0 % count) + count) % count })
    }
}

/// A run of identical slots in a day.
struct ScheduleRange: Equatable, Identifiable {
    let start: Int
    /// Exclusive.
    let end: Int
    let slot: ChronoSlot
    var id: Int { start }

    var label: String { "\(WheelGeometry.timeLabel(boundary: start)) – \(WheelGeometry.timeLabel(boundary: end))" }

    /// The heating periods of a day ("off" runs are left out).
    static func ranges(in daySlots: [ChronoSlot]) -> [ScheduleRange] {
        var result: [ScheduleRange] = []
        var start = 0
        for index in 1...daySlots.count where index == daySlots.count || daySlots[index] != daySlots[start] {
            if daySlots[start] != .off {
                result.append(ScheduleRange(start: start, end: index, slot: daySlots[start]))
            }
            start = index
        }
        return result
    }
}
