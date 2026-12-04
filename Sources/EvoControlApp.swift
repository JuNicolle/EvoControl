import SwiftUI

@main
struct EvoControlApp: App {
    @State private var store = StoveStore.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            // The unit tests run inside the app: leave Bluetooth alone there.
            guard NSClassFromString("XCTestCase") == nil else { return }
            switch phase {
            case .active: store.activate()
            case .background: leaveForeground()
            default: break
            }
        }
    }

    /// Asks for a few seconds so that a pending command reaches the stove before the
    /// connection is released.
    private func leaveForeground() {
        let task = UIApplication.shared.beginBackgroundTask()
        Task {
            await store.deactivate()
            UIApplication.shared.endBackgroundTask(task)
        }
    }
}
