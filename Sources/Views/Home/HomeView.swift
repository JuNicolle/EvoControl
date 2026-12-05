import SwiftUI

/// Everything needed day to day, on one screen.
struct HomeView: View {
    let store: StoveStore

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ConnectionBanner(store: store)
                if let error = store.errorMessage {
                    ErrorBanner(message: error, dismiss: store.dismissError)
                }
                if let state = store.snapshot, state.hasAlarm {
                    AlarmCard(store: store, alarm: StoveAlarm(code: state.alarmCode))
                }
                Group {
                    TemperatureDial(store: store)
                    PowerButton(store: store)
                    if store.snapshot?.pelletReserve == true {
                        Label("Réserve de pellets basse, pensez à recharger.", systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.orange)
                            .card(highlight: .orange)
                    }
                    ScheduleCard(store: store)
                    ModeCard(store: store)
                }
                // Last known values stay visible, greyed, until the stove is read again.
                .disabled(!store.canControl)
                .opacity(store.canControl ? 1 : 0.5)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .animation(.snappy, value: store.canControl)
        }
        .background(Theme.background)
        .refreshable { await store.refresh() }
    }
}
