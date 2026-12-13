import CoreBluetooth
import Foundation
import Observation
import WhoopProtocol

/// The band that the user paired. Stored in UserDefaults.
struct PairedBand: Codable, Equatable {
    var identifier: UUID
    var name: String
    var isWhoop5: Bool
    var serialNumber: String?
    var firmwareVersion: String?

    var family: BandFamily { isWhoop5 ? .whoop5 : .whoop4 }
}

struct DiscoveredBand: Identifiable, Equatable {
    var id: UUID
    var name: String
    var family: BandFamily
}

enum BandError: LocalizedError {
    case notPaired, notInRange, noReply, refused

    var errorDescription: String? {
        switch self {
        case .notPaired: String(localized: "No band is paired. Pair your band in Snoop.")
        case .notInRange: String(localized: "The band is not in range.")
        case .noReply: String(localized: "The band did not reply.")
        case .refused: String(localized: "The band refused the command.")
        }
    }
}

/// The Bluetooth connection to one WHOOP band.
@Observable
final class BandConnection: NSObject {
    enum Status: Equatable {
        case bluetoothUnavailable, notPaired, searching, connected
    }

    private(set) var status: Status = .notPaired
    private(set) var pairedBand: PairedBand? = PairedBand.load()
    private(set) var discoveredBands: [DiscoveredBand] = []
    private(set) var batteryPercent: Double?
    private(set) var heartRate: Int?
    private(set) var isWorn: Bool?
    private(set) var isCharging: Bool?

    /// Each complete, checked frame that is not a command response.
    @ObservationIgnored var onFrame: ((Frame) -> Void)?
    @ObservationIgnored var onLiveHeartRate: ((_ heartRate: Int, _ rrIntervals: [UInt16]) -> Void)?
    @ObservationIgnored var onDoubleTap: (() -> Void)?
    /// Called each time the band is ready for commands.
    @ObservationIgnored var onReady: (() -> Void)?

    @ObservationIgnored private var central: CBCentralManager!
    @ObservationIgnored private var peripheral: CBPeripheral?
    @ObservationIgnored private var scanResults: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var commandCharacteristic: CBCharacteristic?
    @ObservationIgnored private var reassemblers: [CBUUID: Reassembler] = [:]
    @ObservationIgnored private var nextSequence: UInt8 = 1
    @ObservationIgnored private var pendingReplies: [UInt8: CheckedContinuation<CommandResponse, Error>] = [:]
    @ObservationIgnored private var isHandshakeDone = false
    @ObservationIgnored private var batteryTask: Task<Void, Never>?

    static let shared = BandConnection()

    private override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    // MARK: Pairing

    func startScan() {
        discoveredBands = []
        scanResults = [:]
        guard central.state == .poweredOn else { return }
        central.scanForPeripherals(withServices: [BandUUID.whoop4Service, BandUUID.whoop5Service])
    }

    func stopScan() {
        if central.state == .poweredOn { central.stopScan() }
    }

    func pair(_ band: DiscoveredBand) {
        stopScan()
        pairedBand = PairedBand(identifier: band.id, name: band.name, isWhoop5: band.family == .whoop5)
        pairedBand?.save()
        connectToPairedBand()
    }

    func forget() {
        if let peripheral { central.cancelPeripheralConnection(peripheral) }
        PairedBand.remove()
        pairedBand = nil
        peripheral = nil
        resetConnectionState()
        status = central.state == .poweredOn ? .notPaired : .bluetoothUnavailable
    }

    // MARK: Commands

    /// Sends a command and waits for the band's final reply.
    func send(_ command: Command) async throws -> CommandResponse {
        guard let band = pairedBand else { throw BandError.notPaired }
        guard status == .connected, let peripheral, let commandCharacteristic else { throw BandError.notInRange }
        let sequence = nextSequence
        nextSequence = nextSequence == 255 ? 1 : nextSequence + 1
        let bytes = command.frame(sequence: sequence).encoded(for: band.family)

        let timeout = Task {
            try? await Task.sleep(for: .seconds(8))
            pendingReplies.removeValue(forKey: sequence)?.resume(throwing: BandError.noReply)
        }
        defer { timeout.cancel() }
        return try await withCheckedThrowingContinuation { continuation in
            pendingReplies[sequence] = continuation
            peripheral.writeValue(Data(bytes), for: commandCharacteristic, type: .withResponse)
        }
    }

    /// Sends a command and throws if the band does not accept it.
    @discardableResult
    func perform(_ command: Command) async throws -> CommandResponse {
        let response = try await send(command)
        guard response.result == .success else { throw BandError.refused }
        return response
    }

    func vibrate(pulses: Int) async throws {
        guard let band = pairedBand else { throw BandError.notPaired }
        for command in Command.vibrate(pulses: pulses, family: band.family) {
            try await perform(command)
        }
    }

    func stopVibration() async throws {
        guard let band = pairedBand else { throw BandError.notPaired }
        try await perform(.stopVibration(family: band.family))
    }

    /// Waits until the band is connected. Throws if that does not occur in the given time.
    func waitUntilConnected(timeout: Duration = .seconds(10)) async throws {
        guard pairedBand != nil else { throw BandError.notPaired }
        let deadline = ContinuousClock.now + timeout
        while status != .connected || !isHandshakeDone {
            guard ContinuousClock.now < deadline else { throw BandError.notInRange }
            try await Task.sleep(for: .milliseconds(200))
        }
    }

    // MARK: Connection

    private func connectToPairedBand() {
        guard central.state == .poweredOn else {
            status = .bluetoothUnavailable
            return
        }
        guard let band = pairedBand else {
            status = .notPaired
            return
        }
        let known = scanResults[band.identifier]
            ?? central.retrievePeripherals(withIdentifiers: [band.identifier]).first
        guard let known else {
            status = .notPaired
            return
        }
        peripheral = known
        known.delegate = self
        status = .searching
        // This request has no time limit. The system connects when the band comes into range.
        central.connect(known)
    }

    private func resetConnectionState() {
        commandCharacteristic = nil
        reassemblers = [:]
        isHandshakeDone = false
        heartRate = nil
        batteryTask?.cancel()
        for continuation in pendingReplies.values { continuation.resume(throwing: BandError.notInRange) }
        pendingReplies = [:]
    }

    /// The steps after the command channel opens. They run one time for each connection.
    private func runHandshake() async {
        guard let band = pairedBand else { return }
        // The band can refuse one of these steps and still work, so each step is independent.
        if band.family == .whoop4 {
            // On WHOOP 4 the first acknowledged write starts the bond. The system can show a pairing dialog.
            _ = try? await send(.getBatteryLevel)
        }
        if let hello = try? await send(.hello(family: band.family)) {
            var updated = band
            updated.serialNumber = hello.serialNumber(family: band.family) ?? band.serialNumber
            updated.firmwareVersion = hello.whoop5FirmwareVersion ?? band.firmwareVersion
            if updated != band {
                pairedBand = updated
                updated.save()
            }
        }
        _ = try? await send(.setClock(to: .now, family: band.family))
        if band.family == .whoop4 { _ = try? await send(.stopRawStream) }
        _ = try? await send(.setLiveHeartRate(true))
        guard status == .connected else { return }
        isHandshakeDone = true
        batteryTask = Task {
            while !Task.isCancelled {
                if let reply = try? await send(.getBatteryLevel) {
                    batteryPercent = reply.batteryPercent(family: band.family) ?? batteryPercent
                }
                try? await Task.sleep(for: .seconds(300))
            }
        }
        onReady?()
    }

    private func handle(_ frame: Frame, family: BandFamily) {
        if let response = CommandResponse(frame) {
            // A pending reply is not the final reply.
            guard response.result != .pending else { return }
            pendingReplies.removeValue(forKey: response.requestSequence)?.resume(returning: response)
            return
        }
        if let event = BandEvent(frame) {
            switch event.kind {
            case .wristOn: isWorn = true
            case .wristOff: isWorn = false
            case .chargingOn: isCharging = true
            case .chargingOff: isCharging = false
            case .doubleTap: onDoubleTap?()
            default: break
            }
        }
        if let sample = HeartRateSample(frame, family: family), sample.heartRate > 0 {
            heartRate = Int(sample.heartRate)
            onLiveHeartRate?(Int(sample.heartRate), sample.rrIntervals)
        }
        onFrame?(frame)
    }
}

// MARK: - CBCentralManagerDelegate

extension BandConnection: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            connectToPairedBand()
        } else {
            resetConnectionState()
            status = .bluetoothUnavailable
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let family: BandFamily = services.contains(BandUUID.whoop5Service) ? .whoop5 : .whoop4
        scanResults[peripheral.identifier] = peripheral
        guard !discoveredBands.contains(where: { $0.id == peripheral.identifier }) else { return }
        discoveredBands.append(DiscoveredBand(id: peripheral.identifier,
                                              name: peripheral.name ?? String(localized: "WHOOP Band"),
                                              family: family))
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([BandUUID.whoop4Service, BandUUID.whoop5Service, BandUUID.heartRateService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connectToPairedBand()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        resetConnectionState()
        if pairedBand != nil { connectToPairedBand() }
    }
}

// MARK: - CBPeripheralDelegate

extension BandConnection: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let band = pairedBand else { return }
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == BandUUID.commandCharacteristic(for: band.family) {
                commandCharacteristic = characteristic
            } else if characteristic.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
        guard service.uuid == BandUUID.service(for: band.family), commandCharacteristic != nil else { return }
        // The first acknowledged write opens the command channel. On WHOOP 4 it also starts the bond.
        status = .connected
        Task { await runHandshake() }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let band = pairedBand, let data = characteristic.value else { return }
        if characteristic.uuid == BandUUID.heartRateMeasurement {
            if let measurement = StandardHeartRate(Array(data)), measurement.heartRate > 0 {
                heartRate = measurement.heartRate
                onLiveHeartRate?(measurement.heartRate, measurement.rrIntervals)
            }
            return
        }
        let frames = reassemblers[characteristic.uuid, default: Reassembler(family: band.family)].feed(Array(data))
        for bytes in frames {
            if let frame = Frame(bytes: bytes, family: band.family) {
                handle(frame, family: band.family)
            }
        }
    }
}

// MARK: - Identifiers and storage

enum BandUUID {
    static let whoop4Service = CBUUID(string: "61080001-8D6D-82B8-614A-1C8CB0F8DCC6")
    static let whoop5Service = CBUUID(string: "FD4B0001-CCE1-4033-93CE-002D5875F58A")
    static let heartRateService = CBUUID(string: "180D")
    static let heartRateMeasurement = CBUUID(string: "2A37")

    static func service(for family: BandFamily) -> CBUUID {
        family == .whoop4 ? whoop4Service : whoop5Service
    }

    static func commandCharacteristic(for family: BandFamily) -> CBUUID {
        switch family {
        case .whoop4: CBUUID(string: "61080002-8D6D-82B8-614A-1C8CB0F8DCC6")
        case .whoop5: CBUUID(string: "FD4B0002-CCE1-4033-93CE-002D5875F58A")
        }
    }
}

extension PairedBand {
    private static let defaultsKey = "pairedBand"

    static func load() -> PairedBand? {
        UserDefaults.standard.data(forKey: defaultsKey).flatMap { try? JSONDecoder().decode(PairedBand.self, from: $0) }
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.defaultsKey)
    }

    static func remove() {
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }
}
