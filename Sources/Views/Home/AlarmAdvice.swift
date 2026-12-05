import SwiftUI

/// Cause and remedies of an alarm.
struct AlarmAdvice: View {
    let alarm: StoveAlarm

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let cause = alarm.cause {
                Text(cause)
            }
            ForEach(alarm.actions, id: \.self) { action in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("•").accessibilityHidden(true)
                    Text(action)
                }
            }
        }
        .font(.subheadline)
        .fixedSize(horizontal: false, vertical: true)
    }
}
