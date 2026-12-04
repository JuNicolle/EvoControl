import SwiftUI

/// One day as a 24 h wheel (midnight at the top). Dragging along the ring paints it.
struct DayWheel: View {
    let daySlots: [ChronoSlot]
    let brush: ChronoSlot
    /// The day as it would be with these slots painted.
    let painted: (Set<Int>) -> [ChronoSlot]
    let commit: ([ChronoSlot]) -> Void

    @State private var paint: WheelPaint?
    @GestureState private var isDragging = false

    private static let diameter: CGFloat = 300
    private static let thickness: CGFloat = 52

    private var shown: [ChronoSlot] { paint.map { painted($0.slots) } ?? daySlots }

    var body: some View {
        ZStack {
            ForEach(0..<ChronoSchedule.slotsPerDay, id: \.self) { index in
                WheelSegment(index: index, thickness: Self.thickness)
                    .fill(Theme.color(for: shown[index]))
            }
            hourMarks
            VStack(spacing: 4) {
                Image(systemName: brush.systemImage)
                    .font(.title2)
                    .foregroundStyle(brush == .off ? Color.secondary : Theme.color(for: brush))
                Text(centerText)
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                Text(paint == nil ? "Glissez sur l'anneau" : "Relâchez pour valider")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: Self.diameter - 2 * Self.thickness - 50)
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .contentShape(ArcHitShape(thickness: Self.thickness + 8), eoFill: true)
        .highPriorityGesture(drag)
        .onChange(of: isDragging) { _, dragging in
            // A gesture the system cancelled must not leave a preview behind.
            if !dragging { paint = nil }
        }
        .selectionHaptic(paint?.slots)
        .accessibilityElement()
        .accessibilityLabel("Roue des horaires")
        .accessibilityValue(
            ScheduleRange.ranges(in: daySlots).map(\.label).joined(separator: ", "))
        .accessibilityIdentifier("chrono-wheel")
    }

    private var hourMarks: some View {
        ForEach([0, 3, 6, 9, 12, 15, 18, 21], id: \.self) { hour in
            let angle = Double(hour) / 24 * 2 * .pi
            let radius = Self.diameter / 2 - Self.thickness - 14
            Text("\(hour)h")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .offset(x: radius * sin(angle), y: -radius * cos(angle))
        }
    }

    private var centerText: String {
        guard let paint else { return "Journée" }
        let ordered = paint.slots.sorted()
        // A range crossing midnight starts after its gap.
        let gap = zip(ordered, ordered.dropFirst()).first { $1 != $0 + 1 }
        let first = gap?.1 ?? ordered.first ?? 0
        let last = gap?.0 ?? ordered.last ?? 0
        return "\(WheelGeometry.timeLabel(boundary: first))\n\(WheelGeometry.timeLabel(boundary: last + 1))"
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                let center = CGPoint(x: Self.diameter / 2, y: Self.diameter / 2)
                if paint == nil {
                    guard WheelGeometry.isOnRing(
                        value.startLocation, center: center,
                        outerRadius: Self.diameter / 2, thickness: Self.thickness)
                    else { return }
                    paint = WheelPaint(position: WheelGeometry.position(of: value.startLocation, center: center))
                }
                paint?.move(to: WheelGeometry.position(of: value.location, center: center))
            }
            .onEnded { _ in
                if let paint { commit(painted(paint.slots)) }
                paint = nil
            }
    }
}
