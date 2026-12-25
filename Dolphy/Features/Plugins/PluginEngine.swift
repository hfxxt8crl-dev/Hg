import Foundation
import SwiftUI
import JavaScriptCore

struct DolphyPlugin: Identifiable, Hashable {
    var id: String { url.path }
    var name: String
    var version: String
    var summary: String
    var url: URL
    var bundled: Bool
}

/// JavaScript plugin host (JavaScriptCore). The Android build ships DEX-based
/// `.dolphyplugin` bundles; on iOS the equivalent plugin unit is a single JS
/// file with a leading manifest block, executed inside the app sandbox.
///
/// Manifest header:
///   /* DOLPHY {"name":"wifi_scanner","version":"1.0","summary":"..."} */
final class PluginEngine: NSObject, ObservableObject {
    static let shared = PluginEngine()

    @Published private(set) var plugins: [DolphyPlugin] = []
    @Published private(set) var output: [String] = []
    @Published private(set) var isRunning = false

    private var context: JSContext?
    private let stack = "Dolphy"

    func reload() {
        var found: [DolphyPlugin] = []
        for dir in [bundlePluginsURL(), documentsPluginsURL()].compactMap({ $0 }) {
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.pathExtension.lowercased() == "js" {
                if let plugin = Self.readManifest(url: file, bundled: dir == bundlePluginsURL()) {
                    found.append(plugin)
                }
            }
        }
        plugins = found.sorted { $0.name < $1.name }
    }

    private func bundlePluginsURL() -> URL? {
        Bundle.main.url(forResource: "Plugins", withExtension: nil)
    }

    private func documentsPluginsURL() -> URL? {
        let fm = FileManager.default
        guard let base = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("Plugins", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func readManifest(url: URL, bundled: Bool) -> DolphyPlugin? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        var name = url.deletingPathExtension().lastPathComponent
        var version = "1.0"
        var summary = ""
        if let range = text.range(of: "DOLPHY"), let jsonStart = text[range.upperBound...].firstIndex(of: "{"),
           let jsonEnd = text[jsonStart...].firstIndex(of: "}") {
            let jsonText = String(text[jsonStart...jsonEnd])
            if let data = jsonText.data(using: .utf8),
               let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                name = dict["name"] as? String ?? name
                version = dict["version"] as? String ?? version
                summary = dict["summary"] as? String ?? summary
            }
        }
        return DolphyPlugin(name: name, version: version, summary: summary, url: url, bundled: bundled)
    }

    func run(_ plugin: DolphyPlugin) {
        guard let context = JSContext() else { return }
        self.context = context
        output.removeAll()
        isRunning = true

        let log: @convention(block) (String) -> Void = { [weak self] message in
            DispatchQueue.main.async { self?.output.append(message) }
        }
        context.setObject(log, forKeyedSubscript: "dolphyLog" as NSString)
        context.evaluateScript("var console = { log: function(m){ dolphyLog(String(m)); } };")

        let irSend: @convention(block) (String) -> Bool = { json in
            guard let data = json.data(using: .utf8),
                  let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let raw = dict["raw"] as? [Int] else { return false }
            let frequency = dict["frequency"] as? Int ?? 38000
            let command = IRCommand(name: dict["name"] as? String ?? "plugin",
                                    kind: .raw, frequency: frequency, dutyCycle: 0.33, raw: raw)
            IRTransmitter.shared.send(command)
            return true
        }
        context.setObject(irSend, forKeyedSubscript: "dolphyIrSend" as NSString)

        let bleAdvertise: @convention(block) (String, String) -> Bool = { title, name in
            let payload = BLEAdvertisement(serviceUUIDs: [], manufacturerData: nil, localName: name, title: title)
            BLEController.shared.startAdvertising(payload, name: name)
            return true
        }
        context.setObject(bleAdvertise, forKeyedSubscript: "dolphyBleAdvertise" as NSString)

        context.exceptionHandler = { [weak self] _, exception in
            let message = exception?.toString() ?? "unknown error"
            DispatchQueue.main.async {
                self?.output.append("error: \(message)")
                self?.isRunning = false
            }
        }

        guard let source = try? String(contentsOf: plugin.url, encoding: .utf8) else { return }
        context.evaluateScript(source)
        if let main = context.objectForKeyedSubscript("main"), !main.isUndefined {
            main.call(withArguments: [])
        }
        isRunning = false
    }
}

struct ScriptsView: View {
    @StateObject private var engine = PluginEngine.shared
    @State private var draft = "console.log('hello from Dolphy');"

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                DolphyCard(title: "Plugins (\(engine.plugins.count))", systemImage: "puzzlepiece.extension") {
                    Button {
                        engine.reload()
                    } label: {
                        Label("Rescan plugin folder", systemImage: "arrow.clockwise").font(.caption.weight(.semibold))
                    }
                    ForEach(engine.plugins) { plugin in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(plugin.name).font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                                Text("v\(plugin.version) · \(plugin.summary)").font(.caption2).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
                            }
                            Spacer()
                            Button("Run") { engine.run(plugin) }
                                .font(.caption.weight(.semibold))
                                .tint(DolphyTheme.accent)
                        }
                        .padding(.vertical, 3)
                    }
                }

                DolphyCard(title: "Console", systemImage: "terminal") {
                    if engine.output.isEmpty {
                        Text("No output").font(.caption2).foregroundStyle(.white.opacity(0.45))
                    } else {
                        ForEach(Array(engine.output.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.system(.caption2, design: .monospaced)).foregroundStyle(.white.opacity(0.7))
                        }
                    }
                }

                DolphyCard(title: "Python Plugins", systemImage: "curlybraces") {
                    PythonPluginsView()
                }

                DolphyCard(title: "Plugin skeleton", systemImage: "doc.plaintext") {
                    Text("""
                    /* DOLPHY {"name":"demo","version":"1.0","summary":"example"} */
                    function main() { console.log("ran"); }
                    """)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
                }
            }
            .padding(16)
        }
        .background(DolphyTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Scripts")
        .onAppear { engine.reload() }
    }
}
