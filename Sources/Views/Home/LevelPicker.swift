import SwiftUI

/// A row of levels; for fans, the sixth one means automatic.
struct LevelPicker: View {
    let store: StoveStore
    let setting: StoveSetting
    let title: String
    let systemImage: String

    var body: some View {
        let selected = store.value(setting).map { Int($0) } ?? 0
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 24)
                .overlay(alignment: .bottom) {
                    // Tells identical fan rows apart.
                    if setting == .fan2 || setting == .fan3 {
                        Text(setting == .fan2 ? "2" : "3").font(.caption2).offset(y: 12)
                    }
                }
                .accessibilityHidden(true)
            HStack(spacing: 6) {
                ForEach(Int(setting.range.lowerBound)...Int(setting.range.upperBound), id: \.self) { level in
                    Button {
                        store.set(setting, to: Double(level))
                    } label: {
                        Text(level == 6 ? "Auto" : "\(level)")
                            .lineLimit(1)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(level == selected ? .white : .primary)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(level == selected ? Theme.ember : Theme.track, in: .rect(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title) \(level == 6 ? "automatique" : "niveau \(level)")")
                    .accessibilityAddTraits(level == selected ? .isSelected : [])
                }
            }
        }
        .selectionHaptic(selected)
    }
}
