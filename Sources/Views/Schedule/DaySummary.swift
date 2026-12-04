import SwiftUI

/// The day's heating periods, in words.
struct DaySummary: View {
    let daySlots: [ChronoSlot]
    let program: ChronoProgram

    var body: some View {
        let ranges = ScheduleRange.ranges(in: daySlots)
        VStack(alignment: .leading, spacing: 8) {
            if ranges.isEmpty {
                Text("Éteint toute la journée")
                    .foregroundStyle(.secondary)
            }
            ForEach(ranges) { range in
                HStack {
                    Circle()
                        .fill(Theme.color(for: range.slot))
                        .frame(width: 10, height: 10)
                    Text(range.label).monospacedDigit()
                    Spacer()
                    Text(range.slot.name(in: program))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .font(.subheadline)
        .card()
    }
}
