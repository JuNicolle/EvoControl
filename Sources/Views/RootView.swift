import SwiftUI

struct RootView: View {
    let store: StoveStore
    @AppStorage(PreferenceKey.appearance) private var appearance: Appearance = .system
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            HomeView(store: store)
                .navigationTitle("EvoControl")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Réglages", systemImage: "gearshape") { showSettings = true }
                    }
                }
                .sheet(isPresented: $showSettings) {
                    SettingsView(store: store)
                        .preferredColorScheme(appearance.colorScheme)
                }
        }
        .tint(Theme.ember)
        .preferredColorScheme(appearance.colorScheme)
        .stoveHaptics(store.feedback)
    }
}
