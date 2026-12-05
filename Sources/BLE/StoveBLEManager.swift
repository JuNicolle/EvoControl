@preconcurrency import CoreBluetooth
import Foundation

/// CoreBluetooth link to the stove: connects, stays connected, and exchanges one
/// encrypted command at a time.
///
/// Service/characteristic UUIDs (0xABF0 service, 0xABF1 write, 0xABF2 notify) and the
/// advertised name "EDILKAMIN_EP" are documented publicly by
/// https://github.com/netmb/Edilkamin_BT — see EdilkaminFrame.swift.
@MainActor
final class StoveBLEManager: NSObject, StoveConnection {
    // CBUUID isn't Sendable, but these are created once and never mutated.
    private enum BLE {
        nonisolated(unsafe) static let serviceUUID = CBUUID(string: "ABF0")
        nonisolated(unsafe) static let writeCharUUID = CBUUID(string: "ABF1")
        nonisolated(unsafe) static let notifyCharUUID = CBUUID(string: "ABF2")
        static let advertisedName = "EDILKAMIN_EP"
        static let savedPeripheralKey = "stovePeripheralIdentifier"
    }

    private(set) var state: ConnectionState = .idle {
        didSet { if state != oldValue { onStateChange?(state) } }
    }
    var onStateChange: ((ConnectionState) -> Void)?
    private(set) var exchangeLog: [String] = []
    private static let exchangeLogLimit = 40

    /// Created on first `connect()`, so that nothing asks for Bluetooth before that.
    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var wantsConnection = false
    private var pendingContinuation: CheckedContinuation<[UInt8], Error>?
    /// Identifies the request `pendingContinuation` belongs to, so that an older
    /// request's timeout can't fail a newer one.
    private var requestID = 0
    private var searchTimeout: Task<Void, Never>?
    private let queue = AsyncSerialQueue()
    private var lastAlarmResponse: [UInt8]?

    // MARK: - Connection

    func connect() {
        wantsConnection = true
        if central == nil {
            central = CBCentralManager(delegate: self, queue: nil)  // reports its state asynchronously
        } else if let central, central.state != .poweredOn {
            centralStateChanged(central.state)  // say why nothing is happening
        } else {
            startIfPossible()
        }
    }

    func disconnect() {
        wantsConnection = false
        searchTimeout?.cancel()
        if central?.state == .poweredOn {
            central?.stopScan()
            if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        }
        reset()
        state = .disconnected
    }

    private func startIfPossible() {
        guard wantsConnection, let central, central.state == .poweredOn else { return }
        guard state != .ready, state != .connecting, state != .scanning else { return }
        state = .scanning
        // A known stove can be connected directly; scanning too covers a changed identifier.
        if let saved = UserDefaults.standard.string(forKey: BLE.savedPeripheralKey),
            let id = UUID(uuidString: saved),
            let known = central.retrievePeripherals(withIdentifiers: [id]).first
        {
            attach(known)
        }
        central.scanForPeripherals(withServices: [BLE.serviceUUID])
        searchTimeout?.cancel()
        searchTimeout = Task {
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, wantsConnection, state != .ready else { return }
            // Keep searching; just tell the user.
            state = .failed("Poêle introuvable. Approchez-vous, la recherche continue.")
        }
    }

    private func attach(_ candidate: CBPeripheral) {
        if let peripheral, peripheral !== candidate { central?.cancelPeripheralConnection(peripheral) }
        peripheral = candidate
        candidate.delegate = self
        central?.connect(candidate)
    }

    private func reset() {
        writeChar = nil
        peripheral = nil
        pendingContinuation?.resume(throwing: StoveBLEError.notConnected)
        pendingContinuation = nil
    }

    private func retryLater() {
        Task {
            try? await Task.sleep(for: .seconds(1))
            startIfPossible()
        }
    }

    private func abandon(_ failed: CBPeripheral, reason: String) {
        state = .failed(reason)
        central?.cancelPeripheralConnection(failed)  // didDisconnect then retries
    }

    // MARK: - Exchange

    func exchange(_ command: EdilkaminRegisters.Command) async throws -> [UInt8] {
        // The stove answers on a single notify characteristic: one exchange at a time.
        try await queue.run { try await self.performExchange(command) }
    }

    private func performExchange(_ command: EdilkaminRegisters.Command) async throws -> [UInt8] {
        guard state == .ready, let peripheral, let writeChar else { throw StoveBLEError.notConnected }
        let payload = try EdilkaminFrame.encryptedCommand(command.bytes)
        do {
            let response = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[UInt8], Error>) in
                pendingContinuation = continuation
                requestID += 1
                let id = requestID
                Task { await writeFragmented(payload, to: writeChar, of: peripheral) }
                Task {
                    try? await Task.sleep(for: .seconds(8))
                    guard id == requestID, let pending = pendingContinuation else { return }
                    pendingContinuation = nil
                    pending.resume(throwing: StoveBLEError.timeout)
                }
            }
            if Self.isWorthLogging(command.bytes) || isNewAlarm(command.bytes, response: response) {
                logExchange("\(Date().formatted(date: .omitted, time: .standard))\n→ \(Self.hex(command.bytes))\n← \(Self.hex(response))")
            }
            return response
        } catch {
            logExchange("\(Date().formatted(date: .omitted, time: .standard))\n→ \(Self.hex(command.bytes))\n✗ \(error.localizedDescription)")
            throw error
        }
    }

    /// The alarm code is polled: log it only when it changes, to check it on a real fault.
    private func isNewAlarm(_ command: [UInt8], response: [UInt8]) -> Bool {
        guard command == EdilkaminRegisters.readAlarmCode.bytes, response != lastAlarmResponse else { return false }
        lastAlarmResponse = response
        return true
    }

    /// The periodic state reads would push everything useful out of the log: keep the
    /// writes, plus the reads of the clock, schedules and alarm log. Failures are always kept.
    nonisolated static func isWorthLogging(_ command: [UInt8]) -> Bool {
        guard command.count >= 4, command[1] == 3 else { return true }
        let register = UInt16(command[2]) << 8 | UInt16(command[3])
        let alarmLog = 0x033A..<UInt16(0x033C + AlarmHistory.capacity * AlarmHistory.registersPerEntry)
        return [0x0316, ChronoProgram.temperature.register, ChronoProgram.power.register].contains(register)
            || alarmLog.contains(register)
    }

    private static func hex(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
    }

    private func logExchange(_ entry: String) {
        exchangeLog.insert(entry, at: 0)
        if exchangeLog.count > Self.exchangeLogLimit { exchangeLog.removeLast() }
    }

    /// Writes without response (the characteristic rejects "with response"), splitting
    /// payloads above the negotiated length, which CoreBluetooth would not do itself.
    /// Only the schedule write (~128 bytes) can need it, and only on a small MTU.
    private func writeFragmented(
        _ payload: Data, to characteristic: CBCharacteristic, of peripheral: CBPeripheral
    ) async {
        let fragments = Self.writeFragments(
            for: payload, maxLength: peripheral.maximumWriteValueLength(for: .withoutResponse))
        for (index, fragment) in fragments.enumerated() {
            peripheral.writeValue(fragment, for: characteristic, type: .withoutResponse)
            if index < fragments.count - 1 { try? await Task.sleep(for: .milliseconds(20)) }
        }
    }

    nonisolated static func writeFragments(for payload: Data, maxLength: Int) -> [Data] {
        guard maxLength > 0, payload.count > maxLength else { return [payload] }
        return stride(from: 0, to: payload.count, by: maxLength).map {
            Data(payload.dropFirst($0).prefix(maxLength))
        }
    }

    // MARK: - Delegate handlers (main actor)

    private func centralStateChanged(_ newState: CBManagerState) {
        switch newState {
        case .poweredOn:
            state = .idle
            startIfPossible()
        case .poweredOff:
            searchTimeout?.cancel()
            reset()
            state = .failed("Le Bluetooth est désactivé.")
        case .unauthorized:
            state = .failed("Autorisez le Bluetooth pour cette app dans Réglages.")
        case .unsupported:
            state = .failed("Bluetooth indisponible sur cet appareil.")
        default:
            break
        }
    }

    private func discovered(_ candidate: CBPeripheral, name: String?) {
        guard wantsConnection, name == BLE.advertisedName else { return }
        central?.stopScan()
        state = .connecting
        attach(candidate)
    }

    private func connected(_ connectedPeripheral: CBPeripheral) {
        guard wantsConnection, connectedPeripheral === peripheral else { return }
        central?.stopScan()
        state = .connecting
        connectedPeripheral.discoverServices([BLE.serviceUUID])
    }

    private func lost(_ lostPeripheral: CBPeripheral) {
        guard lostPeripheral === peripheral else { return }
        searchTimeout?.cancel()
        reset()
        guard wantsConnection else { return }
        state = .disconnected
        retryLater()
    }

    private func discoveredServices(of target: CBPeripheral) {
        guard target === peripheral else { return }
        guard let service = target.services?.first(where: { $0.uuid == BLE.serviceUUID }) else {
            abandon(target, reason: "Service Bluetooth du poêle introuvable.")
            return
        }
        target.discoverCharacteristics([BLE.writeCharUUID, BLE.notifyCharUUID], for: service)
    }

    private func discoveredCharacteristics(_ characteristics: [CBCharacteristic], of target: CBPeripheral) {
        guard target === peripheral else { return }
        writeChar = characteristics.first { $0.uuid == BLE.writeCharUUID }
        guard writeChar != nil, let notify = characteristics.first(where: { $0.uuid == BLE.notifyCharUUID }) else {
            abandon(target, reason: "Caractéristiques Bluetooth du poêle introuvables.")
            return
        }
        target.setNotifyValue(true, for: notify)
    }

    private func notificationsEnabled(of target: CBPeripheral, error: Error?) {
        guard target === peripheral else { return }
        if let error {
            abandon(target, reason: "Notifications Bluetooth impossibles : \(error.localizedDescription)")
            return
        }
        searchTimeout?.cancel()
        UserDefaults.standard.set(target.identifier.uuidString, forKey: BLE.savedPeripheralKey)
        state = .ready
    }

    private func received(_ data: Data?) {
        guard let continuation = pendingContinuation else { return }
        pendingContinuation = nil
        guard let data else {
            continuation.resume(throwing: StoveBLEError.unexpectedResponse)
            return
        }
        continuation.resume(with: Result { try EdilkaminFrame.decodeResponse(data) })
    }
}

// CoreBluetooth calls back on the main queue (`queue: nil`).
extension StoveBLEManager: CBCentralManagerDelegate, CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let newState = central.state
        MainActor.assumeIsolated { centralStateChanged(newState) }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any], rssi RSSI: NSNumber
    ) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        MainActor.assumeIsolated { discovered(peripheral, name: name) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated { connected(peripheral) }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?
    ) {
        MainActor.assumeIsolated { lost(peripheral) }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?
    ) {
        MainActor.assumeIsolated { lost(peripheral) }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated { discoveredServices(of: peripheral) }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?
    ) {
        let characteristics = service.characteristics ?? []
        MainActor.assumeIsolated { discoveredCharacteristics(characteristics, of: peripheral) }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?
    ) {
        guard characteristic.uuid == CBUUID(string: "ABF2") else { return }
        MainActor.assumeIsolated { notificationsEnabled(of: peripheral, error: error) }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?
    ) {
        guard characteristic.uuid == CBUUID(string: "ABF2") else { return }
        let data = error == nil ? characteristic.value : nil
        MainActor.assumeIsolated { received(data) }
    }
}
