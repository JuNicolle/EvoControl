extension StoveStore {
    /// The app's store, also reachable by the Siri/Shortcuts actions.
    static let shared = StoveStore(connection: StoveBLEManager(), notifier: SystemNotifier())
}
