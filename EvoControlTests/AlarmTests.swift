import XCTest

@testable import EvoControl

@MainActor
final class AlarmTests: XCTestCase {
    private var stove: SimulatedStove!
    private var client: StoveClient { StoveClient(link: stove) }

    override func setUp() async throws {
        stove = SimulatedStove()
        stove.connect()
    }

    func testEveryCodeOfTheOfficialAppHasATitleAndAnAction() {
        for code in UInt8(1)...24 {
            let alarm = StoveAlarm(code: code)
            XCTAssertNotEqual(alarm.title, "Alarme inconnue", "code \(code)")
            XCTAssertFalse(alarm.actions.isEmpty, "code \(code)")
        }
    }

    func testManualTexts() {
        let alarm = StoveAlarm(code: 4)
        XCTAssertEqual(alarm.label, "A04")
        XCTAssertEqual(alarm.title, "Échec de l'allumage")
        XCTAssertNotNil(alarm.cause)
    }

    func testCodesMissingFromTheManualGetNoInventedCause() {
        XCTAssertNil(StoveAlarm(code: 21).cause)
        XCTAssertEqual(StoveAlarm(code: 99).title, "Alarme inconnue")
        XCTAssertEqual(StoveAlarm(code: 99).label, "A99")
    }

    /// Entry layout of the official app: time with its low word first, code in byte 5.
    func testDecodesAnEntry() {
        // 0x65432100 = 1698898176
        let records = AlarmHistory.decode([0x21, 0x00, 0x65, 0x43, 0x00, 0x04, 0x00, 0x00])
        XCTAssertEqual(records, [AlarmRecord(code: 4, date: Date(timeIntervalSince1970: 0x6543_2100))])
    }

    func testSkipsEmptyAndTruncatedEntries() {
        XCTAssertEqual(AlarmHistory.decode([UInt8](repeating: 0, count: 16)), [])
        XCTAssertEqual(AlarmHistory.decode([0x21, 0x00, 0x65]), [])
        XCTAssertEqual(AlarmHistory.decode([]), [])
    }

    func testReadsTheWholeLogMostRecentFirst() async throws {
        let entries = (1...20).map { (code: UInt8($0), date: Date(timeIntervalSince1970: Double($0) * 1000)) }
        stove.storeAlarmLog(entries)

        let history = try await client.readAlarmHistory()

        XCTAssertEqual(history.map(\.code), (1...20).reversed().map(UInt8.init))
        // 1 count read, then 8 + 8 + 4 entries.
        XCTAssertEqual(stove.commands.map { Array($0[2...5]) }, [
            [0x03, 0x3A, 0x00, 0x01], [0x03, 0x3C, 0x00, 0x20], [0x03, 0x5C, 0x00, 0x20], [0x03, 0x7C, 0x00, 0x10],
        ])
    }

    func testEmptyLogReadsNothingElse() async throws {
        stove.storeAlarmLog([])
        let history = try await client.readAlarmHistory()
        XCTAssertEqual(history, [])
        XCTAssertEqual(stove.commands.count, 1)
    }

    func testLogIsCappedToItsCapacity() async throws {
        stove.storeAlarmLog([])
        stove.registers[0x033A] = 200
        _ = try await client.readAlarmHistory()
        let registers = stove.commands.dropFirst().reduce(0) { $0 + Int($1[5]) }
        XCTAssertEqual(registers, AlarmHistory.capacity * AlarmHistory.registersPerEntry)
    }

    func testRepeatedEntriesAreShownOnce() {
        let record = AlarmRecord(code: 3, date: Date(timeIntervalSince1970: 10))
        XCTAssertEqual(AlarmHistory.sorted([record, record]), [record])
    }

    /// The code is in the high byte of 0x02E6, whatever the other registers hold.
    func testActiveAlarmIsReadFromItsHighByte() async throws {
        stove.registers[0x02E5] = 0x0700
        stove.registers[0x02E6] = 0x0400
        let state = try await client.readState()
        XCTAssertTrue(state.hasAlarm)
        XCTAssertEqual(state.alarmCode, 4)
    }

    func testNothingToAcknowledgeWithoutAnAlarm() async {
        do {
            try await client.acknowledgeAlarm()
            XCTFail("expected a rejection")
        } catch {
            XCTAssertTrue(stove.commands.allSatisfy { $0[1] == 3 })
        }
    }

    func testStoreLoadsTheHistoryAndKeepsTheErrorApart() async {
        let store = StoveStore(connection: stove, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        await store.loadAlarmHistory()
        XCTAssertNil(store.alarmHistory, "nothing is read before the stove is")

        stove.disconnect()
        store.activate()
        await store.connectionTask?.value

        stove.nextError = .timeout
        await store.loadAlarmHistory()
        XCTAssertNotNil(store.alarmHistoryError)
        XCTAssertNil(store.errorMessage)

        await store.loadAlarmHistory()
        XCTAssertNil(store.alarmHistoryError)
        XCTAssertEqual(store.alarmHistory?.map(\.code), [4, 3])
        await store.deactivate()
    }

    func testAlarmLogReadsAreKeptInTheBluetoothLog() {
        XCTAssertTrue(StoveBLEManager.isWorthLogging(EdilkaminRegisters.readAlarmCount.bytes))
        XCTAssertTrue(StoveBLEManager.isWorthLogging(EdilkaminRegisters.readAlarmLog(first: 92, count: 8).bytes))
        XCTAssertFalse(StoveBLEManager.isWorthLogging(EdilkaminRegisters.readAlarmCode.bytes))
    }
}
