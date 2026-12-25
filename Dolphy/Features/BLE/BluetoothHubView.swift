import SwiftUI

struct BluetoothHubView: View {
    @EnvironmentObject private var ble: BLEController

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SectionHeader("Bluetooth", subtitle: ble.stateDescription)
                    NavigationLink { BLEScannerView() } label: { tile("Scanner & NRF", "wave.3.right", "Addresses, RSSI, services, manufacturer data") }
                    NavigationLink { BLESpamView() } label: { tile("Spam lab", "megaphone", "Apple, Fast Pair, Easy Setup, Swift Pair, Vivo, Xiaomi, iBeacon") }
                    NavigationLink { BLEChatView() } label: { tile("Dolphy Chat", "bubble.left.and.bubble.right", "Nearby group chat over BLE") }
                    NavigationLink { BLESmartHomeView() } label: { tile("Smart home", "lightbulb", "BLE vendor prefixes and smart light helpers") }
                    NavigationLink { HIDView() } label: { tile("HID keyboard", "keyboard", "Expose a BLE HID keyboard service") }
                }
                .padding(16)
            }
            .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
            .onAppear { ble.activate() }
        }
    }

    private func tile(_ title: String, _ icon: String, _ subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(DolphyTheme.accent)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DolphyTheme.accent.opacity(0.14)))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.92))
                Text(subtitle).font(.caption2).foregroundStyle(.white.opacity(0.5)).lineLimit(2)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.white.opacity(0.3))
        }
        .padding(14)
        .background(DolphyTheme.card())
    }
}

struct BLEScannerView: View {
    @EnvironmentObject private var ble: BLEController

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    StatusPill(text: ble.isScanning ? "Scanning" : "Paused", active: ble.isScanning)
                    Spacer()
                    Button(ble.isScanning ? "Stop" : "Scan") {
                        ble.isScanning ? ble.stopScan() : ble.startScan()
                    }
                    .font(.caption.weight(.semibold))
                }
                DolphyCard(title: "Nearby (\(ble.devices.count))", systemImage: "dot.radiowaves.left.and.right") {
                    if ble.devices.isEmpty {
                        Text("No devices yet").font(.footnote).foregroundStyle(.white.opacity(0.5))
                    } else {
                        ForEach(ble.devices) { device in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(device.displayName).font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                                    Spacer()
                                    Text("\(device.rssi) dBm").font(.caption2).foregroundStyle(DolphyTheme.accent)
                                }
                                Text(device.services.isEmpty ? "no advertised services" : device.services.joined(separator: ", "))
                                    .font(.caption2).foregroundStyle(.white.opacity(0.45)).lineLimit(2)
                                if let manufacturer = device.manufacturer {
                                    Text("MFD \(manufacturer)").font(.caption2).foregroundStyle(.white.opacity(0.35))
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Scanner")
        .onDisappear { ble.stopScan() }
    }
}

struct BLESpamView: View {
    @StateObject private var engine = SpamEngine.shared
    @EnvironmentObject private var ble: BLEController

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                DolphyCard(title: "Mode", systemImage: "slider.horizontal.3") {
                    Picker("Mode", selection: $engine.mode) {
                        ForEach(SpamMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                    HStack {
                        Text("Interval").font(.footnote).foregroundStyle(.white.opacity(0.7))
                        Slider(value: Binding(
                            get: { Double(engine.intervalMs) },
                            set: { engine.intervalMs = Int($0) }
                        ), in: 50...600, step: 10)
                        Text("\(engine.intervalMs) ms").font(.caption2).foregroundStyle(DolphyTheme.accent)
                    }
                }

                DolphyCard(title: "Runtime", systemImage: "waveform.path.ecg") {
                    HStack {
                        StatusPill(text: engine.isRunning ? "Transmitting" : "Stopped", active: engine.isRunning)
                        Spacer()
                        Text("cycles \(engine.cycles)").font(.caption2).foregroundStyle(.white.opacity(0.5))
                    }
                    Text(engine.currentTitle).font(.caption).foregroundStyle(.white.opacity(0.7))
                    DolphyPrimaryButton(title: engine.isRunning ? "Stop" : "Start",
                                        systemImage: engine.isRunning ? "stop.fill" : "play.fill",
                                        tint: engine.isRunning ? DolphyTheme.danger : DolphyTheme.accent) {
                        engine.isRunning ? engine.stop() : engine.start()
                    }
                }

                DolphyCard(title: "Payloads", systemImage: "list.bullet") {
                    ForEach(engine.payloads(for: engine.mode), id: \.title) { payload in
                        Text(payload.title).font(.caption).foregroundStyle(.white.opacity(0.65))
                    }
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Spam lab")
        .onDisappear { engine.stop() }
    }
}
