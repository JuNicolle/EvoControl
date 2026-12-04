import SwiftUI

/// Choose the days that should get the same schedule as `source`.
struct CopyDaysView: View {
    let source: ChronoDay
    let copy: (Set<ChronoDay>) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var targets: Set<ChronoDay> = []

    private var others: [ChronoDay] { ChronoDay.allCases.filter { $0 != source } }

    var body: some View {
        NavigationStack {
            List {
                Section("Raccourcis") {
                    shortcut("Semaine (lundi – vendredi)", days: [.monday, .tuesday, .wednesday, .thursday, .friday])
                    shortcut("Week-end", days: [.saturday, .sunday])
                    shortcut("Tous les jours", days: ChronoDay.allCases)
                }
                Section("Jours") {
                    ForEach(others, id: \.self) { day in
                        Button {
                            targets.formSymmetricDifference([day])
                        } label: {
                            HStack {
                                Text(day.name).foregroundStyle(.primary)
                                Spacer()
                                if targets.contains(day) { Image(systemName: "checkmark") }
                            }
                        }
                        .accessibilityAddTraits(targets.contains(day) ? .isSelected : [])
                    }
                }
            }
            .navigationTitle("Copier \(source.name.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Copier") {
                        copy(targets)
                        dismiss()
                    }
                    .disabled(targets.isEmpty)
                }
            }
        }
        .tint(Theme.ember)
        .presentationDetents([.large])
        .selectionHaptic(targets)
    }

    private func shortcut(_ title: String, days: [ChronoDay]) -> some View {
        Button(title) {
            targets = Set(days).subtracting([source])
        }
    }
}
