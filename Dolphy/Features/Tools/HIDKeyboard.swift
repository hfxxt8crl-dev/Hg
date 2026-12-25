import Foundation
import SwiftUI
import CoreBluetooth

/// BLE HID keyboard peripheral (HID over GATT, service 0x1812).
/// iOS can expose the HID service and send input reports; the host device
/// (computer/tablet) pairs with the phone and receives keystrokes.
final class HIDKeyboard: NSObject, ObservableObject {
    static let shared = HIDKeyboard()

    static let hidService = CBUUID(string: "1812")
    static let reportMap = CBUUID(string: "2A4B")
    static let hidInfo = CBUUID(string: "2A4A")
    static let report = CBUUID(string: "2A4D")
    static let hidControl = CBUUID(string: "2A4C")
    static let protocolMode = CBUUID(string: "2A4E")

    @Published private(set) var isReady = false
    @Published private(set) var lastKey = "-"

    private var manager: CBPeripheralManager?
    private var inputReport: CBMutableCharacteristic?
    private var subscribers: [CBCentral] = []

    private override init() { super.init() }

    private static let reportMapBytes: [UInt8] = [
        0x05, 0x01, 0x09, 0x06, 0xA1, 0x01, 0x85, 0x01,
        0x05, 0x07, 0x19, 0xE0, 0x29, 0xE7, 0x15, 0x00,
        0x25, 0x01, 0x75, 0x01, 0x95, 0x08, 0x81, 0x02,
        0x95, 0x01, 0x75, 0x08, 0x81, 0x01, 0x95, 0x05,
        0x75, 0x01, 0x05, 0x08, 0x19, 0x01, 0x29, 0x05,
        0x91, 0x02, 0x95, 0x01, 0x75, 0x03, 0x91, 0x01,
        0x95, 0x06, 0x75, 0x08, 0x15, 0x00, 0x25, 0x65,
        0x05, 0x07, 0x19, 0x00, 0x29, 0x65, 0x81, 0x00,
        0xC0
    ]

    func start() {
        if manager == nil { manager = CBPeripheralManager(delegate: self, queue: .main) }
    }

    func stop() {
        manager?.removeAllServices()
        manager?.stopAdvertising()
        isReady = false
    }

    func send(_ text: String) {
        for character in text {
            sendKey(character)
        }
    }

    private func sendKey(_ character: Character) {
        guard let mapping = HIDKeymap.map(character), let inputReport = inputReport else { return }
        let (modifier, code) = mapping
        let report: [UInt8] = [modifier, 0x00, code, 0x00, 0x00, 0x00, 0x00, 0x00]
        manager?.updateValue(Data(report), for: inputReport, onSubscribedCentrals: nil)
        lastKey = String(character)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { [weak self] in
            guard let self, let inputReport = self.inputReport else { return }
            let release: [UInt8] = [0, 0, 0, 0, 0, 0, 0, 0]
            self.manager?.updateValue(Data(release), for: inputReport, onSubscribedCentrals: nil)
        }
    }
}

extension HIDKeyboard: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        guard peripheral.state == .poweredOn else { return }
        let info = CBMutableCharacteristic(type: Self.hidInfo, properties: [.read], value: nil, permissions: [.readable])
        let map = CBMutableCharacteristic(type: Self.reportMap, properties: [.read], value: nil, permissions: [.readable])
        let input = CBMutableCharacteristic(type: Self.report, properties: [.read, .notify], value: nil, permissions: [.readable])
        let control = CBMutableCharacteristic(type: Self.hidControl, properties: [.writeWithoutResponse], value: nil, permissions: [.writeable])
        let mode = CBMutableCharacteristic(type: Self.protocolMode, properties: [.read, .writeWithoutResponse], value: nil, permissions: [.readable, .writeable])

        inputReport = input
        let service = CBMutableService(type: Self.hidService, primary: true)
        service.characteristics = [info, map, input, control, mode]

        peripheral.removeAllServices()
        peripheral.add(service)
        peripheral.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [Self.hidService],
            CBAdvertisementDataLocalNameKey: "Dolphy Keyboard"
        ])
        isReady = true
    }
}

enum HIDKeymap {
    static func map(_ character: Character) -> (UInt8, UInt8)? {
        if let ascii = character.asciiValue {
            if ascii >= 0x61 && ascii <= 0x7A { // a-z
                return (0x00, UInt8(ascii - 0x61 + 0x04))
            }
            if ascii >= 0x41 && ascii <= 0x5A { // A-Z
                return (0x02, UInt8(ascii - 0x41 + 0x04))
            }
            if ascii >= 0x31 && ascii <= 0x39 { // 1-9
                return (0x00, UInt8(ascii - 0x31 + 0x1E))
            }
            switch ascii {
            case 0x20: return (0x00, 0x2C) // space
            case 0x0A: return (0x00, 0x28) // enter
            case 0x09: return (0x00, 0x2B) // tab
            case 0x2D: return (0x00, 0x2D) // -
            case 0x5F: return (0x02, 0x2D) // _
            case 0x2E: return (0x00, 0x37) // .
            case 0x2C: return (0x00, 0x36) // ,
            case 0x2F: return (0x00, 0x38) // /
            case 0x3A: return (0x02, 0x33) // :
            case 0x3B: return (0x00, 0x33) // ;
            case 0x40: return (0x02, 0x1F) // @
            case 0x30: return (0x00, 0x27) // 0
            default: return nil
            }
        }
        return nil
    }
}

struct HIDView: View {
    @StateObject private var keyboard = HIDKeyboard.shared
    @State private var text: String = "Hello from Dolphy"

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                DolphyCard(title: "HID keyboard", systemImage: "keyboard") {
                    HStack {
                        StatusPill(text: keyboard.isReady ? "Advertising" : "Idle", active: keyboard.isReady)
                        Spacer()
                        Text(keyboard.lastKey).font(.caption2).foregroundStyle(.white.opacity(0.5))
                    }
                    DolphyPrimaryButton(title: keyboard.isReady ? "Stop" : "Start",
                                        systemImage: keyboard.isReady ? "stop.fill" : "play.fill") {
                        keyboard.isReady ? keyboard.stop() : keyboard.start()
                    }
                }
                DolphyCard(title: "Type", systemImage: "text.cursor") {
                    TextField("Text to send", text: $text, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(1...4)
                    DolphyPrimaryButton(title: "Send text", systemImage: "paperplane") {
                        keyboard.send(text)
                    }
                }
                DolphyCard(title: "Pairing", systemImage: "link") {
                    Text("Open Bluetooth settings on the target device and pair with “Dolphy Keyboard”, then send text here. The host must accept a keyboard profile.")
                        .font(.caption).foregroundStyle(.white.opacity(0.55))
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("HID")
    }
}
