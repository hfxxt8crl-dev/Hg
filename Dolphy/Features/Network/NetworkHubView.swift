import SwiftUI

struct NetworkHubView: View {
    @StateObject private var server = AudioHTTPServer.shared
    @StateObject private var bonjour = BonjourBrowser.shared
    @EnvironmentObject private var state: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    SectionHeader("Network", subtitle: server.status)

                    DolphyCard(title: "Local audio page", systemImage: "waveform") {
                        HStack {
                            StatusPill(text: server.isRunning ? "Serving" : "Stopped", active: server.isRunning)
                            Spacer()
                            Text("\(server.requestCount) req").font(.caption2).foregroundStyle(.white.opacity(0.5))
                        }
                        TextField("Page title", text: $server.pageTitle)
                            .textFieldStyle(.roundedBorder)
                        if let url = server.url {
                            Text(url.absoluteString).font(.caption).foregroundStyle(DolphyTheme.accent).textSelection(.enabled)
                        }
                        DolphyPrimaryButton(title: server.isRunning ? "Stop server" : "Start server",
                                            systemImage: server.isRunning ? "stop.fill" : "play.fill",
                                            tint: server.isRunning ? DolphyTheme.danger : DolphyTheme.accent) {
                            server.isRunning ? server.stop() : server.start()
                        }
                    }

                    DolphyCard(title: "QR for the page", systemImage: "qrcode") {
                        if let url = server.url {
                            QRImage(text: url.absoluteString)
                                .frame(width: 180, height: 180)
                                .padding(6)
                                .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        } else {
                            Text("Start the server to get a QR code").font(.footnote).foregroundStyle(.white.opacity(0.5))
                        }
                    }

                    DolphyCard(title: "LAN discovery", systemImage: "bonjour") {
                        HStack {
                            StatusPill(text: bonjour.isBrowsing ? "Browsing" : "Idle", active: bonjour.isBrowsing)
                            Spacer()
                            Button(bonjour.isBrowsing ? "Stop" : "Browse") {
                                bonjour.isBrowsing ? bonjour.stop() : bonjour.start()
                            }
                            .font(.caption.weight(.semibold))
                        }
                        if bonjour.services.isEmpty {
                            Text("No services advertised on the LAN").font(.caption2).foregroundStyle(.white.opacity(0.45))
                        } else {
                            ForEach(bonjour.services) { service in
                                HStack {
                                    Text(service.name).font(.caption).foregroundStyle(.white.opacity(0.8))
                                    Spacer()
                                    Text(service.type).font(.caption2).foregroundStyle(.white.opacity(0.4))
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        }
    }
}

struct BonjourService: Identifiable, Hashable {
    var id: String { "\(name)|\(type)" }
    var name: String
    var type: String
}

final class BonjourBrowser: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    static let shared = BonjourBrowser()

    @Published private(set) var services: [BonjourService] = []
    @Published private(set) var isBrowsing = false

    private var browser: NetServiceBrowser?

    private override init() { super.init() }

    func start() {
        services.removeAll()
        let browser = NetServiceBrowser()
        browser.delegate = self
        browser.searchForServices(ofType: "_http._tcp.", inDomain: "local.")
        browser.searchForServices(ofType: "_dolphy._tcp.", inDomain: "local.")
        self.browser = browser
        isBrowsing = true
    }

    func stop() {
        browser?.stop()
        browser = nil
        isBrowsing = false
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        let entry = BonjourService(name: service.name, type: service.type)
        if !services.contains(entry) { services.append(entry) }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        services.removeAll { $0.name == service.name && $0.type == service.type }
    }
}
