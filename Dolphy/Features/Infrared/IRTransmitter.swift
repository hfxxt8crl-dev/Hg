import Foundation
import CoreBluetooth
import Network

/// A transport that can push raw IR timings to real hardware reachable from iOS.
protocol IRTransport: AnyObject {
    var name: String { get }
    var isReady: Bool { get }
    func send(_ command: IRCommand, completion: @escaping (Result<Void, Error>) -> Void)
}

enum IRTransportError: LocalizedError {
    case notConnected
    case unsupportedProtocol
    case writeFailed(String)
    case timeout

    var errorDescription: String? {
        switch self {
        case .notConnected: return "IR hardware is not connected"
        case .unsupportedProtocol: return "This record has no transmittable payload"
        case .writeFailed(let reason): return "IR write failed: \(reason)"
        case .timeout: return "IR hardware did not answer in time"
        }
    }
}

// MARK: - BLE IR blaster (Dolphy Bridge profile: service FFF0, characteristic FFF1)

final class BLEIRBlaster: NSObject, IRTransport {
    static let shared = BLEIRBlaster()

    let serviceUUID = CBUUID(string: "FFF0")
    let writeUUID = CBUUID(string: "FFF1")

    var name: String { "BLE IR Blaster" }
    var isReady: Bool { connectedPeripheral != nil && writeCharacteristic != nil }
    var onStateChange: (() -> Void)?

    private var central: CBCentralManager?
    private var connectedPeripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?

    func start() {
        guard central == nil else { return }
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func send(_ command: IRCommand, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let peripheral = connectedPeripheral, let characteristic = writeCharacteristic else {
            completion(.failure(IRTransportError.notConnected)); return
        }
        guard !command.raw.isEmpty else {
            completion(.failure(IRTransportError.unsupportedProtocol)); return
        }
        let packet = Self.packet(frequency: command.frequency, timings: command.raw)
        // Chunk for the 20-byte BLE default MTU, then write without response.
        let chunkSize = 180
        var offset = 0
        while offset < packet.count {
            let end = min(offset + chunkSize, packet.count)
            let chunk = packet.subdata(in: offset..<end)
            peripheral.writeValue(chunk, for: characteristic, type: .withResponse)
            offset = end
        }
        completion(.success(()))
    }

    /// Wire format: 'D','L',1, freq(2 LE), count(2 LE), then count * uint16 LE (microseconds, /10 ticks)
    static func packet(frequency: Int, timings: [Int]) -> Data {
        var data = Data([0x44, 0x4C, 0x01])
        var freq = UInt16(clamping: frequency / 10)
        withUnsafeBytes(of: &freq) { data.append(contentsOf: $0) }
        var count = UInt16(clamping: timings.count)
        withUnsafeBytes(of: &count) { data.append(contentsOf: $0) }
        // Header must be padded to 8 bytes for a stable BLE layout.
        data.append(contentsOf: [0x00, 0x00, 0x00])
        for t in timings {
            var value = UInt16(clamping: min(max(t / 10, 0), 0xFFFE))
            withUnsafeBytes(of: &value) { data.append(contentsOf: $0) }
        }
        return data
    }
}

extension BLEIRBlaster: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            central.scanForPeripherals(withServices: [serviceUUID], options: nil)
        }
        onStateChange?()
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard connectedPeripheral == nil else { return }
        connectedPeripheral = peripheral
        central.stopScan()
        central.connect(peripheral, options: nil)
        peripheral.delegate = self
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([serviceUUID])
        onStateChange?()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        connectedPeripheral = nil
        writeCharacteristic = nil
        central.scanForPeripherals(withServices: [serviceUUID], options: nil)
        onStateChange?()
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services {
            peripheral.discoverCharacteristics([writeUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics where characteristic.uuid == writeUUID {
            writeCharacteristic = characteristic
        }
        onStateChange?()
    }
}

// MARK: - Global Caché iTach / GC-100 over TCP (port 4998)

final class ITachTransport: IRTransport {
    var name: String { "iTach (LAN)" }
    private(set) var host: String?
    private(set) var port: UInt16 = 4998

    var isReady: Bool { host != nil }

    private var connection: NWConnection?

    func configure(host: String, port: UInt16 = 4998) {
        self.host = host
        self.port = port
    }

    func send(_ command: IRCommand, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let host = host else { completion(.failure(IRTransportError.notConnected)); return }
        guard !command.raw.isEmpty else { completion(.failure(IRTransportError.unsupportedProtocol)); return }

        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port) ?? 4998)
        let conn = NWConnection(to: endpoint, using: .tcp)
        connection = conn

        var payload = "sendir,1:1,1,\(command.frequency),1,1"
        for timing in command.raw {
            payload += ",\(max(timing / 10, 1))"
        }
        payload += "\r"

        var finished = false
        func finish(_ result: Result<Void, Error>) {
            guard !finished else { return }
            finished = true
            conn.cancel()
            completion(result)
        }

        conn.stateUpdateHandler = { state in
            switch state {
            case .ready:
                conn.send(content: payload.data(using: .ascii), completion: .contentProcessed { error in
                    if let error { finish(.failure(IRTransportError.writeFailed(error.localizedDescription))) }
                    else { finish(.success(())) }
                })
            case .failed(let error):
                finish(.failure(IRTransportError.writeFailed(error.localizedDescription)))
            default:
                break
            }
        }
        conn.start(queue: .global(qos: .userInitiated))
        DispatchQueue.global().asyncAfter(deadline: .now() + 6) {
            finish(.failure(IRTransportError.timeout))
        }
    }
}

// MARK: - Transport registry

final class IRTransmitter: ObservableObject {
    static let shared = IRTransmitter()

    private(set) var transports: [IRTransport] = [BLEIRBlaster.shared, ITachTransport()]
    @Published var activeIndex: Int = 0
    @Published var lastResult: String = ""

    var active: IRTransport { transports[max(0, min(activeIndex, transports.count - 1))] }

    func iTach() -> ITachTransport? { transports.first { $0 is ITachTransport } as? ITachTransport }

    func send(_ command: IRCommand, completion: ((String) -> Void)? = nil) {
        let transport = active
        transport.send(command) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.lastResult = "Sent \(command.name) via \(transport.name)"
                    completion?("Sent")
                case .failure(let error):
                    self?.lastResult = error.localizedDescription
                    completion?(error.localizedDescription)
                }
            }
        }
    }
}
