import SwiftUI
import CoreBluetooth
import Network

struct ChatMessage: Identifiable, Hashable {
    let id = UUID()
    var author: String
    var text: String
    var outgoing: Bool
    var timestamp: Date = Date()
    var delivered: Bool = false
}

/// BLE chat: a GATT service with one writable+notify characteristic.
/// Messages are framed as `<authorLen:1><author><text>` (UTF-8, max 4096 bytes),
/// matching the Android build's framing rule.
final class BLEChatService: NSObject, ObservableObject {
    static let shared = BLEChatService()

    static let serviceUUID = CBUUID(string: "D0C0A11E-1E11-4C3A-9F2B-1A2B3C4D5E6F")
    static let charUUID = CBUUID(string: "D0C0A11E-1E11-4C3A-9F2B-1A2B3C4D5E70")

    @Published var displayName: String = UserDefaults.standard.string(forKey: "dolphy.chat.name") ?? "Dolphy"
    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var peers: [UUID: String] = [:]
    @Published private(set) var isHosting = false

    private var peripheralManager: CBPeripheralManager?
    private var central: CBCentralManager?
    private var char: CBMutableCharacteristic?
    private var peerPeripherals: [UUID: CBPeripheral] = [:]

    private override init() { super.init() }

    func start() {
        UserDefaults.standard.set(displayName, forKey: "dolphy.chat.name")
        if peripheralManager == nil {
            peripheralManager = CBPeripheralManager(delegate: self, queue: .main)
        }
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main)
        }
    }

    func stop() {
        peripheralManager?.stopAdvertising()
        peripheralManager?.removeAllServices()
        central?.stopScan()
        isHosting = false
    }

    func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let packet = Self.frame(author: displayName, text: trimmed)
        messages.append(ChatMessage(author: displayName, text: trimmed, outgoing: true, delivered: false))
        char?.value = packet
        peripheralManager?.updateValue(packet, for: char!, onSubscribedCentrals: nil)
    }

    func receive(_ data: Data) {
        guard let (author, text) = Self.unframe(data) else { return }
        messages.append(ChatMessage(author: author, text: text, outgoing: false, delivered: true))
        if messages.count > 500 { messages.removeFirst(messages.count - 500) }
    }

    static func frame(author: String, text: String) -> Data {
        let a = Data(author.utf8).prefix(32)
        var out = Data([UInt8(a.count)])
        out.append(a)
        out.append(Data(text.utf8).prefix(4064))
        return out
    }

    static func unframe(_ data: Data) -> (String, String)? {
        guard let first = data.first else { return nil }
        let len = Int(first)
        guard data.count >= len + 1 else { return nil }
        let authorData = data.subdata(in: 1..<(1 + len))
        let textData = data.subdata(in: (1 + len)..<data.count)
        guard let author = String(data: authorData, encoding: .utf8),
              let text = String(data: textData, encoding: .utf8) else { return nil }
        return (author, text)
    }
}

extension BLEChatService: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        guard peripheral.state == .poweredOn else { return }
        let characteristic = CBMutableCharacteristic(type: Self.charUUID,
                                                     properties: [.write, .notify, .read],
                                                     value: nil,
                                                     permissions: [.writeable, .readable])
        char = characteristic
        let service = CBMutableService(type: Self.serviceUUID, primary: true)
        service.characteristics = [characteristic]
        peripheral.removeAllServices()
        peripheral.add(service)
        peripheral.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [Self.serviceUUID],
            CBAdvertisementDataLocalNameKey: displayName
        ])
        isHosting = true
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for request in requests {
            if let value = request.value { receive(value) }
            peripheral.respond(to: request, withResult: .success)
        }
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral,
                           didSubscribeTo characteristic: CBCharacteristic) {
        peers[central.identifier] = central.identifier.uuidString
    }
}

extension BLEChatService: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            central.scanForPeripherals(withServices: [Self.serviceUUID], options: nil)
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        if peerPeripherals[peripheral.identifier] != nil { return }
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? "peer"
        guard name != displayName else { return }
        peerPeripherals[peripheral.identifier] = peripheral
        peers[peripheral.identifier] = name
        peripheral.delegate = self
        central.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.serviceUUID])
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics([Self.charUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == Self.charUUID {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if let value = characteristic.value { receive(value) }
    }
}

struct BLEChatView: View {
    @StateObject private var chat = BLEChatService.shared
    @State private var draft: String = ""

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(chat.messages) { message in
                            HStack {
                                if message.outgoing { Spacer() }
                                VStack(alignment: message.outgoing ? .trailing : .leading, spacing: 3) {
                                    Text(message.author).font(.caption2).foregroundStyle(.white.opacity(0.45))
                                    Text(message.text)
                                        .font(.subheadline)
                                        .padding(.horizontal, 12).padding(.vertical, 8)
                                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(message.outgoing ? DolphyTheme.accent.opacity(0.24) : Color.white.opacity(0.08)))
                                        .foregroundStyle(.white.opacity(0.92))
                                }
                                if !message.outgoing { Spacer() }
                            }
                            .id(message.id)
                        }
                    }
                    .padding(16)
                }
                .onChange(of: chat.messages.count) { _ in
                    if let last = chat.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }

            HStack(spacing: 10) {
                TextField("Message", text: $draft)
                    .textFieldStyle(.roundedBorder)
                Button {
                    chat.send(draft)
                    draft = ""
                } label: {
                    Image(systemName: "paperplane.fill").foregroundStyle(DolphyTheme.accent)
                }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(12)
            .background(.ultraThinMaterial)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Dolphy Chat")
        .onAppear { chat.start() }
        .onDisappear { chat.stop() }
        .toolbar {
            peerStatusToolbar
        }
    }

    private var peerStatusToolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarTrailing) {
            StatusPill(text: "peers \(chat.peers.count)", active: chat.isHosting)
        }
    }
}
