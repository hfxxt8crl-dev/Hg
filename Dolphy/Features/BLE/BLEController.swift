import Foundation
import CoreBluetooth
import Combine

struct DiscoveredDevice: Identifiable, Hashable {
    var id: UUID
    var name: String
    var rssi: Int
    var services: [String]
    var manufacturer: String?

    var displayName: String { name.isEmpty ? "Unknown device" : name }
}

final class BLEController: NSObject, ObservableObject {
    static let shared = BLEController()

    @Published private(set) var isScanning = false
    @Published private(set) var isAdvertising = false
    @Published private(set) var devices: [DiscoveredDevice] = []
    @Published private(set) var stateDescription = "Bluetooth idle"

    private var central: CBCentralManager?
    private var peripheral: CBPeripheralManager?
    private var pendingScan = false

    var onAdvertisementSent: (() -> Void)?

    override private init() { super.init() }

    func activate() {
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main, options: [
                CBCentralManagerOptionShowPowerAlertKey: true
            ])
        }
        if peripheral == nil {
            peripheral = CBPeripheralManager(delegate: self, queue: .main)
        }
    }

    func startScan() {
        activate()
        guard let central, central.state == .poweredOn else { pendingScan = true; return }
        devices.removeAll()
        isScanning = true
        central.scanForPeripherals(withServices: nil,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        stateDescription = "Scanning"
    }

    func stopScan() {
        isScanning = false
        central?.stopScan()
        stateDescription = "Idle"
    }

    func startAdvertising(_ data: BLEAdvertisement, name: String? = nil) {
        activate()
        guard let peripheral, peripheral.state == .poweredOn else { return }
        peripheral.stopAdvertising()
        var payload: [String: Any] = [CBAdvertisementDataServiceUUIDsKey: data.serviceUUIDs.map { CBUUID(string: $0) }]
        if let name { payload[CBAdvertisementDataLocalNameKey] = name }
        peripheral.startAdvertising(payload)
        isAdvertising = true
    }

    func stopAdvertising() {
        peripheral?.stopAdvertising()
        peripheral?.removeAllServices()
        isAdvertising = false
        stateDescription = "Idle"
    }

    func updateStateName(_ text: String) { stateDescription = text }
}

extension BLEController: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            stateDescription = "Bluetooth on"
            if pendingScan { pendingScan = false; startScan() }
        case .unauthorized: stateDescription = "Bluetooth permission denied"
        case .poweredOff: stateDescription = "Bluetooth off"
        default: stateDescription = "Bluetooth unavailable"
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        let services = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID])?.map { $0.uuidString } ?? []
        let manufacturer = (advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data)?
            .prefix(2).map { String(format: "%02X", $0) }.joined(separator: " ")

        let device = DiscoveredDevice(id: peripheral.identifier, name: name, rssi: RSSI.intValue,
                                      services: services, manufacturer: manufacturer)
        DispatchQueue.main.async {
            if let index = self.devices.firstIndex(where: { $0.id == device.id }) {
                self.devices[index] = device
                self.devices.sort { $0.rssi > $1.rssi }
            } else {
                self.devices.append(device)
                self.devices.sort { $0.rssi > $1.rssi }
                if self.devices.count > 200 { self.devices.removeLast(self.devices.count - 200) }
            }
        }
    }
}

extension BLEController: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        if peripheral.state != .poweredOn { isAdvertising = false }
    }

    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let error { stateDescription = "Advertise failed: \(error.localizedDescription)" }
        onAdvertisementSent?()
    }
}
