import Foundation
import Observation

/// The app's single source of truth about the stove.
///
/// Commands are only accepted while the data on screen was read from the stove during
/// the current connection, and nothing is queued for a later one: a heating appliance
/// must not act on a tap made minutes earlier.
@MainActor
@Observable
final class StoveStore {
    private(set) var connectionState: ConnectionState
    /// Last state read, possibly from an earlier session (see `isFresh`).
    private(set) var snapshot: StoveState?
    /// Whether `snapshot` was read during the current connection.
    private(set) var isFresh = false
    /// Values chosen by the user and not yet confirmed by the stove.
    private(set) var pending: [StoveSetting: Double] = [:]
    private(set) var pendingToggles: [StoveToggle: Bool] = [:]
    private(set) var errorMessage: String?
    private(set) var feedback: Feedback?
    /// Number of user commands in flight.
    private(set) var busyCount = 0
    private(set) var stoveClock: StoveClock?
    /// The stove's alarm log, `nil` until read.
    private(set) var alarmHistory: [AlarmRecord]?
    private(set) var alarmHistoryError: String?
    private(set) var isLoadingAlarmHistory = false

    // Weekly schedule being edited.
    private(set) var schedule: ChronoSchedule?
    private(set) var scheduleOnStove: ChronoSchedule?
    private(set) var scheduleProgram: ChronoProgram = .temperature

    private(set) var isPreview = false
    private(set) var userDisconnected = false

    @ObservationIgnored private var connection: any StoveConnection
    @ObservationIgnored private let realConnection: any StoveConnection
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private let pollInterval: Duration
    @ObservationIgnored private let notifier: any Notifying
    @ObservationIgnored private let queue = AsyncSerialQueue()
    @ObservationIgnored private var debouncers: [StoveSetting: Task<Void, Never>] = [:]
    @ObservationIgnored private var polling: Task<Void, Never>?
    @ObservationIgnored private var isActive = false
    @ObservationIgnored private(set) var connectionTask: Task<Void, Never>?

    private static let snapshotKey = "lastStoveState"
    private static let notifiedAlarmKey = "lastNotifiedAlarm"

    init(
        connection: any StoveConnection,
        defaults: UserDefaults = .standard,
        debounce: Duration = .seconds(1),
        pollInterval: Duration = .seconds(20),
        notifier: any Notifying = SilentNotifier()
    ) {
        self.notifier = notifier
        self.connection = connection
        self.realConnection = connection
        self.defaults = defaults
        self.debounce = debounce
        self.pollInterval = pollInterval
        connectionState = connection.state
        if let data = defaults.data(forKey: Self.snapshotKey) {
            snapshot = try? JSONDecoder().decode(StoveState.self, from: data)
        }
        observe(connection)
    }

    private var client: StoveClient { StoveClient(link: connection) }
    var exchangeLog: [String] { connection.exchangeLog }
    var isBusy: Bool { busyCount > 0 }
    var canControl: Bool { isFresh && connectionState == .ready }
    var isScheduleDirty: Bool { schedule != scheduleOnStove }

    // MARK: - Lifecycle

    /// The app came to the foreground.
    func activate() {
        isActive = true
        guard !userDisconnected else { return }
        // Still connected (left and came back before the release): resume polling.
        let wasReady = connection.state == .ready
        connection.connect()
        if wasReady, polling == nil { connectionChanged(.ready) }
    }

    /// The app is leaving the foreground: send what the user already chose, then free
    /// the stove (it accepts a single connection).
    func deactivate() async {
        isActive = false
        stopPolling()
        await flushPending()
        try? await queue.run {}  // let commands already in flight finish
        // The user may have come back while we were sending.
        guard !isActive else { return activate() }
        connection.disconnect()
        userDisconnected = false  // "Déconnecter" only lasts until the app is left
    }

    func disconnectByUser() {
        userDisconnected = true
        cancelPending()
        connection.disconnect()
    }

    func reconnect() {
        userDisconnected = false
        errorMessage = nil
        connection.connect()
    }

    /// Switches to a simulated stove, to look around without hardware.
    func startPreview() {
        connection.onStateChange = nil
        connection.disconnect()
        isPreview = true
        userDisconnected = false
        connection = SimulatedStove()
        observe(connection)
        connection.connect()
    }

    func stopPreview() {
        connection.onStateChange = nil
        isPreview = false
        connection = realConnection
        snapshot = nil
        isFresh = false
        schedule = nil
        scheduleOnStove = nil
        stoveClock = nil
        alarmHistory = nil
        alarmHistoryError = nil
        observe(connection)
        connectionState = connection.state
        connection.connect()
    }

    private func observe(_ observed: any StoveConnection) {
        observed.onStateChange = { [weak self] in self?.connectionChanged($0) }
    }

    private func connectionChanged(_ state: ConnectionState) {
        connectionState = state
        guard state == .ready else {
            isFresh = false
            cancelPending()
            stopPolling()
            return
        }
        connectionTask = Task {
            do {
                try await queue.run { try await self.loadAfterConnecting() }
                errorMessage = nil
                emit(.connected)
            } catch {
                report(error)
            }
            if connectionState == .ready { startPolling() }
            await updateReminders()
        }
    }

    private func loadAfterConnecting() async throws {
        try await readAndStore()
        // A wrong clock makes the schedule fire at the wrong time; a failure here
        // must not block the rest of the app.
        do { try await syncClock() } catch { report(error) }
    }

    private func startPolling() {
        stopPolling()
        polling = Task { [weak self, pollInterval] in
            while !Task.isCancelled {
                try? await Task.sleep(for: pollInterval)
                guard !Task.isCancelled else { return }
                await self?.refresh()
            }
        }
    }

    private func stopPolling() {
        polling?.cancel()
        polling = nil
    }

    // MARK: - Reading

    func refresh() async {
        guard connectionState == .ready else { return }
        do {
            try await queue.run { try await self.readAndStore() }
        } catch {
            report(error)
        }
    }

    private func readAndStore() async throws {
        let state = try await client.readState()
        guard connection.state == .ready else { return }
        snapshot = state
        isFresh = true
        await notifyAlarmIfNew(state.alarmCode)
        if !isPreview, let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.snapshotKey)
        }
    }

    // MARK: - Clock

    private func syncClock() async throws {
        var clock = try await client.readClock()
        if clock.needsSync(now: Date()) {
            try await client.setClock(StoveClock(date: Date()))
            clock = try await client.readClock()
        }
        stoveClock = clock
    }

    func setClockNow() async {
        await perform {
            try await self.client.setClock(StoveClock(date: Date()))
            self.stoveClock = try await self.client.readClock()
        }
    }

    // MARK: - Commands

    /// Runs one user command, then reads the state back.
    @discardableResult
    private func perform(
        success: Feedback.Kind = .success, _ command: @escaping @MainActor () async throws -> Void
    ) async -> Bool {
        guard canControl else {
            report(StoveBLEError.notConnected)
            return false
        }
        busyCount += 1
        defer { busyCount -= 1 }
        do {
            try await queue.run {
                try await command()
                try await self.readAndStore()
            }
            errorMessage = nil
            emit(success)
            return true
        } catch {
            report(error)
            await refresh()  // show what the stove actually holds
            return false
        }
    }

    /// The state of a switch: the user's choice while in flight, else the stove's.
    func isOn(_ toggle: StoveToggle) -> Bool {
        pendingToggles[toggle] ?? snapshot.map(toggle.value(in:)) ?? false
    }

    @discardableResult
    func set(_ toggle: StoveToggle, on: Bool) async -> Bool {
        guard canControl else {
            report(StoveBLEError.notConnected)
            return false
        }
        pendingToggles[toggle] = on
        defer { pendingToggles[toggle] = nil }
        let kind: Feedback.Kind = toggle == .power ? (on ? .powerOn : .powerOff) : .success
        let done = await perform(success: kind) { try await toggle.send(on, with: self.client) }
        if done, toggle == .chrono || toggle == .automatic { await updateReminders() }
        return done
    }

    func acknowledgeAlarm() async {
        await perform { try await self.client.acknowledgeAlarm() }
    }

    func loadAlarmHistory() async {
        guard canControl, !isLoadingAlarmHistory else { return }
        isLoadingAlarmHistory = true
        defer { isLoadingAlarmHistory = false }
        do {
            alarmHistory = try await queue.run { try await self.client.readAlarmHistory() }
            alarmHistoryError = nil
        } catch {
            alarmHistoryError = error.localizedDescription
        }
    }

    // MARK: - Debounced settings

    /// The value to display: the user's choice while in flight, else the stove's.
    func value(_ setting: StoveSetting) -> Double? {
        pending[setting] ?? snapshot.flatMap(setting.value(in:))
    }

    /// Records a choice and sends it once the user stops changing it.
    func set(_ setting: StoveSetting, to value: Double) {
        guard canControl else { return }
        pending[setting] = setting.clamped(value)
        debouncers[setting]?.cancel()
        debouncers[setting] = Task { [debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { return }
            await self.commit(setting)
        }
    }

    private func commit(_ setting: StoveSetting) async {
        debouncers[setting] = nil
        guard let value = pending[setting] else { return }
        if value != snapshot.flatMap(setting.value(in:)) {
            await perform { try await setting.send(value, with: self.client) }
        }
        if pending[setting] == value, debouncers[setting] == nil { pending[setting] = nil }
    }

    func flushPending() async {
        let settings = Array(debouncers.keys)
        for setting in settings {
            debouncers[setting]?.cancel()
            await commit(setting)
        }
    }

    private func cancelPending() {
        for task in debouncers.values { task.cancel() }
        debouncers = [:]
        pending = [:]
    }

    // MARK: - Schedule

    /// Reads the program matching the stove's current mode. Unsent edits are kept.
    func loadSchedule() async {
        guard canControl, let snapshot else { return }
        let program = ChronoProgram(automaticMode: snapshot.automaticMode)
        if program == scheduleProgram, schedule != nil, isScheduleDirty { return }
        do {
            let read = try await queue.run { try await self.client.readSchedule(program) }
            scheduleProgram = program
            schedule = read
            scheduleOnStove = read
            errorMessage = nil
        } catch {
            report(error)
        }
    }

    func updateSchedule(_ newSchedule: ChronoSchedule) {
        guard schedule != nil else { return }
        schedule = newSchedule
    }

    func discardScheduleChanges() {
        schedule = scheduleOnStove
    }

    /// Writes the edited program and reads it back to check the stove kept it.
    @discardableResult
    func sendSchedule() async -> Bool {
        guard let edited = schedule else { return false }
        let program = scheduleProgram
        let done = await perform {
            try await self.client.writeSchedule(edited, program: program)
            let stored = try await self.client.readSchedule(program)
            self.scheduleOnStove = stored
            guard stored == edited else {
                throw StoveBLEError.rejected("Le poêle n'a pas enregistré la programmation telle qu'envoyée.")
            }
        }
        if done { await updateReminders() }
        return done
    }

    // MARK: - Notifications

    private func isEnabled(_ key: String) -> Bool {
        defaults.object(forKey: key) as? Bool ?? true
    }

    /// Plans a warning one hour before each upcoming start of the weekly schedule.
    /// Reads the program the stove follows; when that fails the earlier plan is kept.
    func updateReminders() async {
        guard !isPreview, let snapshot else { return }
        guard isEnabled(PreferenceKey.scheduleReminder), snapshot.isChronoOn else {
            await notifier.replaceReminders([])
            return
        }
        let program = ChronoProgram(automaticMode: snapshot.automaticMode)
        guard let read = try? await queue.run({ try await self.client.readSchedule(program) }) else { return }
        let now = Date()
        let starts = ScheduleReminder.upcomingStarts(in: read, after: now)
        await notifier.replaceReminders(ScheduleReminder.notices(for: starts, now: now))
    }

    /// Warns once per alarm, even when the app is no longer on screen.
    private func notifyAlarmIfNew(_ code: UInt8) async {
        guard !isPreview else { return }
        let last = defaults.integer(forKey: Self.notifiedAlarmKey)
        guard code != 0 else {
            if last != 0 { defaults.removeObject(forKey: Self.notifiedAlarmKey) }
            return
        }
        guard Int(code) != last, isEnabled(PreferenceKey.alarmNotice) else { return }
        defaults.set(Int(code), forKey: Self.notifiedAlarmKey)
        let alarm = StoveAlarm(code: code)
        await notifier.post(
            Notice(
                id: "alarm-\(code)", title: "Alarme du poêle : \(alarm.label)", body: alarm.title, fireDate: nil))
    }

    // MARK: - Messages

    func dismissError() { errorMessage = nil }

    private func report(_ error: Error) {
        errorMessage = error.localizedDescription
        emit(.error)
    }

    private func emit(_ kind: Feedback.Kind) {
        feedback = Feedback(kind: kind, id: (feedback?.id ?? 0) + 1)
    }
}
