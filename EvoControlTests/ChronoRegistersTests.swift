import XCTest

@testable import EvoControl

final class ChronoRegistersTests: XCTestCase {
    func testReadChronoOnOffTargetsRegister0x0522() {
        XCTAssertEqual(
            EdilkaminRegisters.readChronoOnOff.bytes,
            [1, 3, 0x05, 0x22, 0x00, 0x01]
        )
    }

    func testReadChronoEconomyPresetTargetsRegister0x04CC() {
        XCTAssertEqual(
            EdilkaminRegisters.readChronoEconomyPreset.bytes,
            [1, 3, 0x04, 0xCC, 0x00, 0x01]
        )
    }

    func testReadChronoComfortPresetTargetsRegister0x04CD() {
        XCTAssertEqual(
            EdilkaminRegisters.readChronoComfortPreset.bytes,
            [1, 3, 0x04, 0xCD, 0x00, 0x01]
        )
    }

    func testWriteChronoOnOffKeepsHighByteAndSetsLowByte() {
        let command = EdilkaminRegisters.writeChronoOnOff(preservingHighByteOf: 0x0200, on: true)
        XCTAssertEqual(command.bytes, [1, 6, 0x05, 0x22, 0x02, 0x01])
    }

    func testWriteChronoOnOffClearsLowByte() {
        let command = EdilkaminRegisters.writeChronoOnOff(preservingHighByteOf: 0x0201, on: false)
        XCTAssertEqual(command.bytes, [1, 6, 0x05, 0x22, 0x02, 0x00])
    }

    func testWriteChronoOnOffPreservesHighBitsUntouched() {
        let command = EdilkaminRegisters.writeChronoOnOff(preservingHighByteOf: 0xFF00, on: true)
        XCTAssertEqual(command.bytes, [1, 6, 0x05, 0x22, 0xFF, 0x01])
    }

    func testWriteChronoEconomyPresetEncodesTenthsOfADegreeWithinRange() {
        let command = EdilkaminRegisters.writeChronoEconomyPreset(celsius: 16)
        XCTAssertEqual(command.bytes, [1, 6, 0x04, 0xCC, 0x00, 0xA0])  // 16.0 °C -> 160
    }

    func testWriteChronoEconomyPresetEncodesHalfDegreeStep() {
        let command = EdilkaminRegisters.writeChronoEconomyPreset(celsius: 18.5)
        XCTAssertEqual(command.bytes, [1, 6, 0x04, 0xCC, 0x00, 0xB9])  // 18.5 °C -> 185
    }

    func testWriteChronoEconomyPresetClampsBelowRange() {
        let command = EdilkaminRegisters.writeChronoEconomyPreset(celsius: 0)
        XCTAssertEqual(command.bytes, [1, 6, 0x04, 0xCC, 0x00, 0x32])  // 5.0 °C -> 50
    }

    func testWriteChronoEconomyPresetClampsAboveRange() {
        let command = EdilkaminRegisters.writeChronoEconomyPreset(celsius: 100)
        XCTAssertEqual(command.bytes, [1, 6, 0x04, 0xCC, 0x01, 0x5E])  // 35.0 °C -> 350
    }

    func testWriteChronoComfortPresetEncodesTenthsOfADegreeWithinRange() {
        let command = EdilkaminRegisters.writeChronoComfortPreset(celsius: 20)
        XCTAssertEqual(command.bytes, [1, 6, 0x04, 0xCD, 0x00, 0xC8])  // 20.0 °C -> 200
    }

    func testWriteChronoComfortPresetClampsBelowRange() {
        let command = EdilkaminRegisters.writeChronoComfortPreset(celsius: -10)
        XCTAssertEqual(command.bytes, [1, 6, 0x04, 0xCD, 0x00, 0x32])  // 5.0 °C -> 50
    }

    func testWriteChronoComfortPresetClampsAboveRange() {
        let command = EdilkaminRegisters.writeChronoComfortPreset(celsius: 50)
        XCTAssertEqual(command.bytes, [1, 6, 0x04, 0xCD, 0x01, 0x5E])  // 35.0 °C -> 350
    }

    func testAutomaticModeProgramLivesAt0x04CE() {
        XCTAssertEqual(
            EdilkaminRegisters.readChronoSchedule(ChronoProgram(automaticMode: true)).bytes,
            [1, 3, 0x04, 0xCE, 0x00, 42]
        )
    }

    func testManualModeProgramLivesAt0x04F8() {
        XCTAssertEqual(
            EdilkaminRegisters.readChronoSchedule(ChronoProgram(automaticMode: false)).bytes,
            [1, 3, 0x04, 0xF8, 0x00, 42]
        )
    }

    func testWriteChronoScheduleUsesFunction0x10WithRegisterCountAndByteCount() {
        let payload = (0..<84).map { UInt8($0) }
        let command = EdilkaminRegisters.writeChronoSchedule(.power, payload: payload)
        XCTAssertEqual(Array(command.bytes.prefix(7)), [1, 0x10, 0x04, 0xF8, 0x00, 42, 84])
        XCTAssertEqual(Array(command.bytes.dropFirst(7)), payload)
    }

    func testAutomaticModeFlagIsTheHighByte() {
        XCTAssertEqual(EdilkaminRegisters.writeAutomaticMode(on: true).bytes, [1, 6, 0x05, 0x23, 0x01, 0x01])
        XCTAssertEqual(EdilkaminRegisters.writeAutomaticMode(on: false).bytes, [1, 6, 0x05, 0x23, 0x00, 0x01])
        XCTAssertTrue(EdilkaminRegisters.isAutomaticMode(registerValue: 0x0101))
        XCTAssertFalse(EdilkaminRegisters.isAutomaticMode(registerValue: 0x0001))
        XCTAssertFalse(EdilkaminRegisters.isAutomaticMode(registerValue: 0x0000))
    }

    func testClockReadAndWriteTargetRegister0x0316() {
        XCTAssertEqual(EdilkaminRegisters.readClock.bytes, [1, 3, 0x03, 0x16, 0x00, 4])
        let clock = StoveClock(year: 2026, month: 12, day: 4, hour: 23, minute: 5, second: 9, weekday: 5)
        XCTAssertEqual(
            EdilkaminRegisters.writeClock(clock).bytes,
            [1, 0x10, 0x03, 0x16, 0x00, 5, 10, 12, 4, 0x07, 0xEA, 5, 23, 5, 9, 1, 0]
        )
    }
}
