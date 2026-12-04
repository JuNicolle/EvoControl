import SwiftUI

/// One half-hour of the wheel.
struct WheelSegment: Shape {
    let index: Int
    let thickness: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let step = 360.0 / Double(ChronoSchedule.slotsPerDay)
        // A thin gap between segments, wider on full hours.
        let leading = index.isMultiple(of: 2) ? 0.8 : 0.3
        let start = Angle.degrees(Double(index) * step - 90 + leading)
        let end = Angle.degrees(Double(index + 1) * step - 90 - 0.3)
        var path = Path()
        path.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
        path.addArc(center: center, radius: radius - thickness, startAngle: end, endAngle: start, clockwise: true)
        path.closeSubpath()
        return path
    }
}
