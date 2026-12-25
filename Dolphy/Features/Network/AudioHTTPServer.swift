import Foundation
import Network

/// Local audio page server: serves an HTML player plus audio files to the LAN.
/// Mirrors the Android `LocalAudioServer`: tries ports 8080...8110, exposes
/// a stop endpoint and reports the URL used by the QR screen.
final class AudioHTTPServer: ObservableObject {
    static let shared = AudioHTTPServer()

    @Published private(set) var isRunning = false
    @Published private(set) var port: UInt16 = 0
    @Published private(set) var status = "Stopped"
    @Published private(set) var requestCount = 0
    @Published var pageTitle = "Dolphy audio"

    private var listener: NWListener?
    private var connections: [NWConnection] = []
    private let queue = DispatchQueue(label: "dolphy.http")

    var url: URL? {
        guard isRunning, port != 0 else { return nil }
        return URL(string: "http://\(Self.lanAddress() ?? "127.0.0.1"):\(port)/")
    }

    func start() {
        guard !isRunning else { return }
        for candidate in UInt16(8080)...UInt16(8110) {
            if let listener = try? NWListener(using: .tcp, on: NWEndpoint.Port(rawValue: candidate)!) {
                self.listener = listener
                self.port = candidate
                listener.newConnectionHandler = { [weak self] connection in
                    self?.accept(connection)
                }
                listener.stateUpdateHandler = { [weak self] state in
                    switch state {
                    case .ready:
                        DispatchQueue.main.async {
                            self?.isRunning = true
                            self?.status = "Serving on port \(candidate)"
                        }
                    case .failed(let error):
                        DispatchQueue.main.async {
                            self?.isRunning = false
                            self?.status = "Failed: \(error.localizedDescription)"
                        }
                    default: break
                    }
                }
                listener.start(queue: queue)
                return
            }
        }
        status = "No free port in 8080-8110"
    }

    func stop() {
        listener?.cancel()
        listener = nil
        connections.forEach { $0.cancel() }
        connections.removeAll()
        isRunning = false
        status = "Stopped"
    }

    private func accept(_ connection: NWConnection) {
        connections.append(connection)
        connection.stateUpdateHandler = { [weak self] state in
            if case .ready = state { self?.receive(on: connection) }
        }
        connection.start(queue: queue)
    }

    private func receive(on connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] data, _, _, _ in
            guard let self else { return }
            let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            DispatchQueue.main.async { self.requestCount += 1 }
            let (status, contentType, body) = self.route(request)
            var header = "HTTP/1.1 \(status)\r\n"
            header += "Content-Type: \(contentType)\r\n"
            header += "Content-Length: \(body.count)\r\n"
            header += "Connection: close\r\n\r\n"
            var response = Data(header.utf8)
            response.append(body)
            connection.send(content: response, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    private func route(_ request: String) -> (String, String, Data) {
        let firstLine = request.split(separator: "\r\n").first.map(String.init) ?? ""
        let path = firstLine.split(separator: " ").dropFirst().first.map(String.init) ?? "/"

        if path == "/" || path == "/index.html" {
            return ("200 OK", "text/html; charset=utf-8", Data(html().utf8))
        }
        if path == "/api/state" {
            let json = "{\"running\":\(isRunning),\"port\":\(port),\"title\":\"\(pageTitle)\"}"
            return ("200 OK", "application/json", Data(json.utf8))
        }
        if path == "/api/stop" {
            DispatchQueue.main.async { self.stop() }
            return ("200 OK", "application/json", Data("{\"stopped\":true}".utf8))
        }
        if path.hasPrefix("/audio/") {
            let name = String(path.dropFirst("/audio/".count))
            if let fileURL = Bundle.main.url(forResource: name, withExtension: nil),
               let data = try? Data(contentsOf: fileURL) {
                return ("200 OK", "audio/mpeg", data)
            }
            return ("404 Not Found", "text/plain", Data("audio not found".utf8))
        }
        return ("404 Not Found", "text/plain", Data("not found".utf8))
    }

    private func html() -> String {
        """
        <!doctype html><html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width,initial-scale=1">
        <title>\(pageTitle)</title>
        <style>
        body{font-family:-apple-system,system-ui,sans-serif;background:#0b0d14;color:#e8ecf5;margin:0;padding:28px}
        h1{font-size:20px;font-weight:600}
        .card{background:#151a26;border:1px solid #232b3c;border-radius:16px;padding:18px;margin-top:14px}
        button{background:#2f6df6;border:0;border-radius:10px;color:#fff;padding:11px 16px;font-size:15px}
        audio{width:100%;margin-top:10px}
        .muted{color:#8b93a7;font-size:13px}
        </style></head><body>
        <h1>Dolphy audio page</h1>
        <div class="card"><audio controls src=""></audio>
        <p class="muted">Pick a file on the phone to stream.</p></div>
        <div class="card"><button onclick="fetch('/api/stop')">Stop server</button></div>
        </body></html>
        """
    }

    static func lanAddress() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }
        for ptr in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            guard interface.ifa_addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: interface.ifa_name)
            guard name.hasPrefix("en") else { continue }
            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                           &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                address = String(cString: hostname)
                break
            }
        }
        return address
    }
}
