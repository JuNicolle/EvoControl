import SwiftUI

/// The room temperature in the middle of an arc that sets the target temperature:
/// drag along the arc, or use − and +.
struct TemperatureDial: View {
    let store: StoveStore

    private static let sweep = 0.75  // of a full turn, open at the bottom
    private static let diameter: CGFloat = 230
    private static let lineWidth: CGFloat = 22

    private var range: ClosedRange<Double> { StoveSetting.target.range }
    private var target: Double { store.value(.target) ?? range.lowerBound }
    private var fraction: Double { (target - range.lowerBound) / (range.upperBound - range.lowerBound) }

    var body: some View {
        ZStack {
            arc(to: 1).stroke(Theme.track, style: stroke)
            arc(to: fraction)
                .stroke(
                    store.isOn(.power) ? AnyShapeStyle(Theme.ember.gradient) : AnyShapeStyle(Color.secondary),
                    style: stroke)
            Circle()
                .fill(.white)
                .shadow(radius: 3)
                .frame(width: Self.lineWidth + 6)
                .offset(y: -(Self.diameter - Self.lineWidth) / 2)
                .rotationEffect(.degrees(-135 + 270 * fraction))

            VStack(spacing: 2) {
                Text(store.snapshot.map { temperature($0.ambient) } ?? "--")
                    .font(.system(size: 54, weight: .semibold, design: .rounded))
                    .contentTransition(.numericText())
                Text("dans la pièce")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label("Consigne \(store.value(.target).map(temperature) ?? "--")", systemImage: "target")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ember)
                    .contentTransition(.numericText())
                    .padding(.top, 6)
            }

            HStack(spacing: 56) {
                stepButton("Baisser la consigne", systemImage: "minus", delta: -0.5)
                stepButton("Monter la consigne", systemImage: "plus", delta: 0.5)
            }
            .offset(y: Self.diameter / 2 - 24)
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .contentShape(ArcHitShape(thickness: Self.lineWidth + 24), eoFill: true)
        .gesture(DragGesture(minimumDistance: 4).onChanged { drag($0.location) })
        .padding(.top, 6)
        .animation(.snappy, value: target)
        .selectionHaptic(target)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Température")
    }

    private var stroke: StrokeStyle { StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round) }

    private func arc(to fraction: Double) -> some Shape {
        Circle()
            .inset(by: Self.lineWidth / 2)
            .trim(from: 0, to: Self.sweep * fraction)
            .rotation(.degrees(135))
    }

    private func temperature(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1))))°"
    }

    private func stepButton(_ title: String, systemImage: String, delta: Double) -> some View {
        Button {
            store.set(.target, to: target + delta)
        } label: {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .frame(width: 48, height: 48)
                .background(Theme.cardFill, in: .circle)
                .overlay { Circle().strokeBorder(Theme.track) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func drag(_ location: CGPoint) {
        let center = CGPoint(x: Self.diameter / 2, y: Self.diameter / 2)
        // Clockwise angle from the start of the arc (bottom left).
        var degrees = atan2(location.x - center.x, center.y - location.y) * 180 / .pi + 135
        if degrees < 0 { degrees += 360 }
        // In the open part at the bottom, stick to the nearest end.
        if degrees > 270 { degrees = degrees > 315 ? 0 : 270 }
        let value = range.lowerBound + degrees / 270 * (range.upperBound - range.lowerBound)
        if StoveSetting.target.clamped(value) != target { store.set(.target, to: value) }
    }
}
