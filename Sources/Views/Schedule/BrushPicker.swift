import SwiftUI

/// The mode that dragging on the wheel applies.
struct BrushPicker: View {
    @Binding var selection: ChronoSlot
    let program: ChronoProgram

    var body: some View {
        HStack(spacing: 8) {
            ForEach([ChronoSlot.comfort, .economy, .off], id: \.self) { slot in
                Button {
                    selection = slot
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: slot.systemImage)
                            .foregroundStyle(slot == .off ? Color.secondary : Theme.color(for: slot))
                        Text(slot.name(in: program))
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Theme.cardFill, in: .rect(cornerRadius: 14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(
                                slot == selection ? Theme.ember : Theme.track,
                                lineWidth: slot == selection ? 2.5 : 1)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(slot == selection ? .isSelected : [])
                .accessibilityIdentifier("chrono-brush-\(slot.rawValue)")
            }
        }
        .selectionHaptic(selection)
    }
}
