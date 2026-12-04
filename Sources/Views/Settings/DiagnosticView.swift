import SwiftUI

/// Recent Bluetooth exchanges, to share when something does not behave.
struct DiagnosticView: View {
    let log: [String]

    var body: some View {
        List {
            if log.isEmpty {
                Text("Aucun échange pour l'instant.")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(log.enumerated()), id: \.offset) { _, entry in
                Text(entry)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
            }
        }
        .navigationTitle("Journal Bluetooth")
        .toolbar {
            ShareLink(item: log.joined(separator: "\n\n"))
                .disabled(log.isEmpty)
        }
    }
}
