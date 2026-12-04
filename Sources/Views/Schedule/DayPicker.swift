import SwiftUI

struct DayPicker: View {
    @Binding var selection: ChronoDay

    var body: some View {
        HStack(spacing: 4) {
            ForEach(ChronoDay.allCases, id: \.self) { day in
                Button {
                    selection = day
                } label: {
                    Text(day.shortName)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(day == selection ? .white : .primary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(day == selection ? Theme.ember : Theme.track, in: .rect(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(day.name)
                .accessibilityAddTraits(day == selection ? .isSelected : [])
                .accessibilityIdentifier("chrono-day-\(day.rawValue)")
            }
        }
        .selectionHaptic(selection)
    }
}
