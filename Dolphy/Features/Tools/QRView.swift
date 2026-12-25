import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

struct QRImage: View {
    let text: String
    var foreground: Color = .black
    var background: Color = .white

    var body: some View {
        Image(uiImage: QRImage.render(text: text, foreground: foreground, background: background) ?? UIImage())
            .interpolation(.none)
            .resizable()
            .scaledToFit()
    }

    static func render(text: String, foreground: Color = .black, background: Color = .white) -> UIImage? {
        guard !text.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        let colored = scaled.applyingFilter("CIFalseColor", parameters: [
            "inputColor0": CIColor(color: UIColor(foreground)),
            "inputColor1": CIColor(color: UIColor(background))
        ])
        let context = CIContext()
        guard let cgImage = context.createCGImage(colored, from: colored.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

struct QRView: View {
    @EnvironmentObject private var state: AppState
    @State private var mode: QRMode = .text
    @State private var text: String = "https://t.me/Dolphy_app_official"
    @State private var ssid: String = ""
    @State private var password: String = ""
    @State private var contactName: String = ""
    @State private var contactPhone: String = ""

    enum QRMode: String, CaseIterable, Identifiable {
        case text, url, wifi, contact
        var id: String { rawValue }
        var title: String {
            switch self {
            case .text: return "Text"
            case .url: return "URL"
            case .wifi: return "Wi-Fi"
            case .contact: return "Contact"
            }
        }
    }

    var payload: String {
        switch mode {
        case .text: return text
        case .url: return text.hasPrefix("http") ? text : "https://\(text)"
        case .wifi: return "WIFI:T:WPA;S:\(ssid);P:\(password);;"
        case .contact:
            return "BEGIN:VCARD\nVERSION:3.0\nFN:\(contactName)\nTEL:\(contactPhone)\nEND:VCARD"
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Mode", selection: $mode) {
                    ForEach(QRMode.allCases) { mode in Text(mode.title).tag(mode) }
                }
                .pickerStyle(.segmented)

                QRImage(text: payload)
                    .frame(width: 220, height: 220)
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                DolphyCard(title: "Payload", systemImage: "square.and.pencil") {
                    switch mode {
                    case .text, .url:
                        TextField("Content", text: $text, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .lineLimit(1...3)
                    case .wifi:
                        TextField("SSID", text: $ssid).textFieldStyle(.roundedBorder)
                        SecureField("Password", text: $password).textFieldStyle(.roundedBorder)
                    case .contact:
                        TextField("Name", text: $contactName).textFieldStyle(.roundedBorder)
                        TextField("Phone", text: $contactPhone).textFieldStyle(.roundedBorder)
                    }
                    DolphyPrimaryButton(title: "Copy payload", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = payload
                        state.showToast("Copied")
                    }
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("QR")
    }
}

struct ToolsHubView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SectionHeader("Tools", subtitle: "QR, printers, casts and scripts")
                    NavigationLink { QRView() } label: { tile("QR generator", "qrcode", "Text, URL, Wi-Fi, contact") }
                    NavigationLink { HIDView() } label: { tile("HID keyboard", "keyboard", "BLE keyboard for paired hosts") }
                    NavigationLink { AudioPageToolsView() } label: { tile("Audio page", "waveform", "Serve audio to the LAN") }
                    NavigationLink { PrinterView() } label: { tile("Printers", "printer", "AirPrint discovery and printing") }
                    NavigationLink { ScriptsView() } label: { tile("Scripts", "chevron.left.forwardslash.chevron.right", "JavaScript plugin engine") }
                }
                .padding(16)
            }
            .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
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
                Text(subtitle).font(.caption2).foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.white.opacity(0.3))
        }
        .padding(14)
        .background(DolphyTheme.card())
    }
}

struct AudioPageToolsView: View {
    @StateObject private var server = AudioHTTPServer.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                DolphyCard(title: "Server", systemImage: "server.rack") {
                    HStack {
                        StatusPill(text: server.isRunning ? "Serving" : "Stopped", active: server.isRunning)
                        Spacer()
                        Text(server.status).font(.caption2).foregroundStyle(.white.opacity(0.45))
                    }
                    if let url = server.url { Text(url.absoluteString).font(.caption).foregroundStyle(DolphyTheme.accent) }
                    DolphyPrimaryButton(title: server.isRunning ? "Stop" : "Start",
                                        systemImage: server.isRunning ? "stop.fill" : "play.fill") {
                        server.isRunning ? server.stop() : server.start()
                    }
                }
                DolphyCard(title: "Player page", systemImage: "qrcode") {
                    if let url = server.url {
                        QRImage(text: url.absoluteString).frame(width: 200, height: 200)
                            .padding(8).background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    Text("Open the page from another device on the same network.").font(.caption2).foregroundStyle(.white.opacity(0.45))
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Audio page")
    }
}

struct PrinterView: View {
    @State private var text = "Dolphy test page"

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                DolphyCard(title: "AirPrint", systemImage: "printer") {
                    TextField("Page content", text: $text, axis: .vertical)
                        .textFieldStyle(.roundedBorder).lineLimit(2...6)
                    DolphyPrimaryButton(title: "Open print dialog", systemImage: "printer.fill") {
                        let controller = UIPrintInteractionController.shared
                        let info = UIPrintInfo(dictionary: nil)
                        info.jobName = "Dolphy"
                        info.outputType = .general
                        controller.printInfo = info
                        let renderer = UIMarkupTextPrintFormatter(markupText: "<h1>Dolphy</h1><pre>\(text)</pre>")
                        controller.printFormatter = renderer
                        controller.present(animated: true)
                    }
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Printers")
    }
}
