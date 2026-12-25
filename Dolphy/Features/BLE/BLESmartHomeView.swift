import SwiftUI

struct VendorPrefix: Identifiable {
    var id: String { name }
    var name: String
    var prefix: [UInt8]
    var note: String
}

struct BLESmartHomeView: View {
    private let vendors: [VendorPrefix] = [
        VendorPrefix(name: "Philips Hue", prefix: [0x02, 0x01, 0x06], note: "BLE mesh bulbs"),
        VendorPrefix(name: "Yeelight", prefix: [0x0A, 0x03, 0x00], note: "MiBeacon frames"),
        VendorPrefix(name: "Elk-BLEDOM", prefix: [0x0D, 0x00, 0x01], note: "cheap LED controllers"),
        VendorPrefix(name: "Xiaomi MiBeacon", prefix: [0x95, 0xFE], note: "sensor telemetry"),
        VendorPrefix(name: "Tuya", prefix: [0xA2, 0x01], note: "UUID 0xA201"),
        VendorPrefix(name: "Govee", prefix: [0xEC, 0x88], note: "H6xxx series")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                DolphyCard(title: "Vendor prefixes", systemImage: "lightbulb") {
                    ForEach(vendors) { vendor in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(vendor.name).font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                                Spacer()
                                Text(vendor.prefix.map { String(format: "%02X", $0) }.joined(separator: " "))
                                    .font(.caption2).foregroundStyle(DolphyTheme.accent)
                            }
                            Text(vendor.note).font(.caption2).foregroundStyle(.white.opacity(0.45))
                        }
                        .padding(.vertical, 3)
                    }
                }
                DolphyCard(title: "Notes", systemImage: "info.circle") {
                    Text("Matching a vendor prefix is a hint, not proof of protocol compatibility. Pairing behaviour depends on the device firmware.")
                        .font(.caption).foregroundStyle(.white.opacity(0.55))
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Smart home")
    }
}
