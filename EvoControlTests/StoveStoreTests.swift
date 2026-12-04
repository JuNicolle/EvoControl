import XCTest

@testable import EvoControl

@MainActor
final class StoveStoreTests: XCTestCase {
    private var stove: SimulatedStove!
    private var defaults: UserDefaults!
    private var store: StoveStore!

    override func setUp() async throws {
        stove = SimulatedStove()
        defaults = UserDefaults(suiteName: "StoveStoreTests")!
        defaults.removePersistentDomain(forName: "StoveStoreTests")
        store = makeStore()
    }

    private func makeStore(debounce: Duration = .milliseconds(20)) -> StoveStore {
        StoveStore(connection: stove, defaults: defaults, debounce: debounce, pollInterval: .seconds(60))
    }

    private func connect() async {
        store.activate()
        await store.connectionTask?.value
    }

    private var writes: [[UInt8]] { stove.commands.filter { $0[1] != 3 } }

    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(150))
    }

    func testConnectingReadsTheStoveAndAllowsControl() async {
        XCTAssertFalse(store.canControl)
        await connect()
        XCTAssertTrue(store.canControl)
        XCTAssertEqual(store.snapshot?.ambient, 21.4)
        XCTAssertEqual(store.feedback?.kind, .connected)
        XCTAssertNotNil(store.stoveClock)
        XCTAssertTrue(writes.isEmpty, "a correct clock must not be rewritten")
    }

    func testAWrongClockIsSetAtConnection() async {
        stove.registers[0x0317] = 2000
        await connect()
        XCTAssertEqual(writes.map { Array($0.prefix(4)) }, [[1, 0x10, 0x03, 0x16]])
        XCTAssertEqual(store.stoveClock?.needsSync(now: Date()), false)
    }

    func testLastValuesSurviveARestartButCannotBeActedOn() async {
        await connect()
        let restarted = StoveStore(connection: SimulatedStove(), defaults: defaults)
        XCTAssertEqual(restarted.snapshot?.ambient, 21.4)
        XCTAssertFalse(restarted.canControl)
    }

    func testSeveralQuickChangesSendOnlyTheLastOne() async throws {
        await connect()
        store.set(.target, to: 22)
        store.set(.target, to: 22.5)
        store.set(.target, to: 23)
        XCTAssertEqual(store.value(.target), 23)
        XCTAssertTrue(writes.isEmpty)
        try await settle()
        XCTAssertEqual(writes, [[1, 6, 0x05, 0x25, 0x00, 230]])
        XCTAssertTrue(store.pending.isEmpty)
        XCTAssertEqual(store.feedback?.kind, .success)
    }

    func testValuesAreClampedToTheSettingRange() async {
        await connect()
        store.set(.target, to: 80)
        XCTAssertEqual(store.value(.target), 35)
        store.set(.power, to: 0)
        XCTAssertEqual(store.value(.power), 1)
    }

    func testLeavingTheAppSendsThePendingChoiceThenDisconnects() async {
        store = makeStore(debounce: .seconds(30))
        await connect()
        store.set(.target, to: 19)
        await store.deactivate()
        XCTAssertEqual(writes, [[1, 6, 0x05, 0x25, 0x00, 190]])
        XCTAssertEqual(stove.state, .disconnected)
    }

    func testNothingIsKeptForLaterWhenTheConnectionDrops() async throws {
        await connect()
        store.set(.target, to: 25)
        stove.loseConnection()
        XCTAssertFalse(store.canControl)
        XCTAssertTrue(store.pending.isEmpty)
        await store.set(.power, on: false)
        XCTAssertEqual(store.feedback?.kind, .error)
        stove.connect()
        await store.connectionTask?.value
        try await settle()
        XCTAssertTrue(writes.isEmpty)
    }

    func testComingBackWhileStillSendingKeepsTheConnection() async {
        store = makeStore(debounce: .seconds(30))
        await connect()
        store.set(.target, to: 19)
        let leaving = Task { await store.deactivate() }
        await Task.yield()
        store.activate()
        await leaving.value
        await store.connectionTask?.value
        XCTAssertEqual(stove.state, .ready)
    }

    func testDisconnectingByHandLastsUntilTheAppIsLeft() async {
        await connect()
        store.disconnectByUser()
        store.activate()
        XCTAssertEqual(stove.state, .disconnected)
        await store.deactivate()
        await connect()
        XCTAssertEqual(stove.state, .ready)
    }

    func testPowerToggleWritesAndReportsIt() async {
        await connect()
        XCTAssertTrue(store.isOn(.power))
        let sent = await store.set(.power, on: false)
        XCTAssertTrue(sent)
        XCTAssertFalse(store.isOn(.power))
        XCTAssertEqual(store.feedback?.kind, .powerOff)
    }

    func testOtherTogglesReachTheirRegisters() async {
        await connect()
        await store.set(.relax, on: true)
        await store.set(.chrono, on: true)
        await store.set(.automatic, on: true)
        XCTAssertEqual(stove.registers[0x052B], 0x0101)
        XCTAssertEqual(stove.registers[0x0522], 0x0001)
        XCTAssertEqual(stove.registers[0x0523], 0x0101)
        XCTAssertTrue(store.isOn(.automatic))
    }

    func testAFailedCommandShowsTheErrorAndTheRealState() async {
        await connect()
        stove.nextError = .timeout
        let sent = await store.set(.power, on: false)
        XCTAssertFalse(sent)
        XCTAssertTrue(store.isOn(.power))
        XCTAssertEqual(store.errorMessage, StoveBLEError.timeout.localizedDescription)
        store.dismissError()
        XCTAssertNil(store.errorMessage)
    }

    func testPowerLevelIsRefusedInAutomaticMode() async throws {
        await connect()
        await store.set(.automatic, on: true)
        store.set(.power, to: 5)
        try await settle()
        XCTAssertNotNil(store.errorMessage)
        XCTAssertEqual(store.value(.power), 3)
    }

    func testFanAndPresetSettingsAreSent() async throws {
        await connect()
        store.set(.fan1, to: 5)
        store.set(.fan2, to: 2)
        store.set(.economyPreset, to: 17)
        store.set(.comfortPreset, to: 21.5)
        try await settle()
        XCTAssertEqual(stove.registers[0x0529], 0x0503)
        XCTAssertEqual(stove.registers[0x052A], 0x0002)
        XCTAssertEqual(stove.registers[0x04CC], 170)
        XCTAssertEqual(stove.registers[0x04CD], 215)
    }

    func testScheduleFollowsTheModeAndIsOnlySentOnRequest() async {
        await connect()
        await store.loadSchedule()
        XCTAssertEqual(store.scheduleProgram, .power)
        var edited = store.schedule!
        edited[.monday, slot: 0] = .economy
        store.updateSchedule(edited)
        XCTAssertTrue(store.isScheduleDirty)
        XCTAssertTrue(writes.isEmpty)
        await store.loadSchedule()
        XCTAssertEqual(store.schedule, edited, "unsent edits are kept")

        let sent = await store.sendSchedule()
        XCTAssertTrue(sent)
        XCTAssertFalse(store.isScheduleDirty)
        XCTAssertEqual(Array(writes.last!.prefix(4)), [1, 0x10, 0x04, 0xF8])
    }

    func testDiscardingRestoresTheStoveSchedule() async {
        await connect()
        await store.set(.automatic, on: true)
        await store.loadSchedule()
        XCTAssertEqual(store.scheduleProgram, .temperature)
        let original = store.schedule
        var edited = original!
        edited[.sunday, slot: 47] = .comfort
        store.updateSchedule(edited)
        store.discardScheduleChanges()
        XCTAssertEqual(store.schedule, original)
    }

    func testAlarmCanBeAcknowledgedOnceOff() async {
        stove.registers[0x02E5] = 7
        stove.registers[0x02E6] = 0x0300
        stove.registers[0x031C] = 0
        await connect()
        XCTAssertEqual(store.snapshot?.hasAlarm, true)
        await store.acknowledgeAlarm()
        XCTAssertEqual(stove.registers[0x031C], 0x0002)
    }

    func testShortcutConnectsThenSwitchesThePower() async throws {
        store.disconnectByUser()
        let changed = try await store.setPowerFromShortcut(on: false)
        XCTAssertTrue(changed)
        XCTAssertEqual(stove.registers[0x031C], 0)
        let again = try await store.setPowerFromShortcut(on: false)
        XCTAssertFalse(again)
    }

    func testShortcutReportsAFailedCommand() async throws {
        await connect()
        stove.nextError = .timeout
        do {
            _ = try await store.setPowerFromShortcut(on: false)
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error.localizedDescription, StoveBLEError.timeout.localizedDescription)
        }
    }

    func testPreviewUsesASimulatedStoveAndLeavesTheRealOneAlone() async {
        store.startPreview()
        await store.connectionTask?.value
        XCTAssertTrue(store.canControl)
        XCTAssertTrue(stove.commands.isEmpty)
        store.stopPreview()
        XCTAssertFalse(store.isPreview)
        XCTAssertNil(store.schedule)
    }

    func testModbusExceptionsAndStrayAnswersAreErrors() async {
        final class Fixed: StoveLink {
            let response: [UInt8]
            init(_ response: [UInt8]) { self.response = response }
            func exchange(_ command: EdilkaminRegisters.Command) async throws -> [UInt8] { response }
        }
        func error(from response: [UInt8], _ operation: (StoveClient) async throws -> Void) async -> StoveBLEError? {
            do {
                try await operation(StoveClient(link: Fixed(response)))
                return nil
            } catch {
                return error as? StoveBLEError
            }
        }
        let refused = await error(from: [1, 0x86, 2]) { try await $0.setTargetTemperature(celsius: 20) }
        XCTAssertEqual(refused, .modbusException(2))
        let stray = await error(from: [1, 6, 5]) { _ = try await $0.readClock() }
        XCTAssertEqual(stray, .unexpectedResponse)
        let short = await error(from: [1, 3, 2, 0, 0]) { _ = try await $0.readClock() }
        XCTAssertEqual(short, .unexpectedResponse)
    }
}
