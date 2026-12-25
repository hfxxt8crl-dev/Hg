import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct DolphyPythonPlugin: Identifiable, Hashable {
    var id: String { url.path }
    let name: String
    let summary: String
    let url: URL
}

/// Python plugin discovery and execution. Python is embedded in the iOS app;
/// package installation is build-time only, because arbitrary desktop wheels
/// cannot safely be installed or loaded on iOS at runtime.
final class PythonPluginEngine: ObservableObject {
    static let shared = PythonPluginEngine()

    @Published private(set) var plugins: [DolphyPythonPlugin] = []
    @Published private(set) var output = "Python runtime has not started."
    @Published private(set) var isRunning = false
    @Published private(set) var runtimeAvailable = false

    private init() {}

    func report(_ message: String) { output = message }

    func reload() {
        let fm = FileManager.default
        let documents = fm.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("PythonPlugins", isDirectory: true)
        if let documents, !fm.fileExists(atPath: documents.path) {
            try? fm.createDirectory(at: documents, withIntermediateDirectories: true)
        }
        let bundled = Bundle.main.resourceURL?.appendingPathComponent("Python/app/plugins", isDirectory: true)
        var found: [DolphyPythonPlugin] = []
        for directory in [bundled, documents].compactMap({ $0 }) {
            let files = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            for url in files where url.pathExtension.lowercased() == "py" {
                let source = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
                let firstLine = source.components(separatedBy: .newlines).first ?? ""
                let name = firstLine.hasPrefix("# DOLPHY ") ? String(firstLine.dropFirst(9)) : url.deletingPathExtension().lastPathComponent
                found.append(DolphyPythonPlugin(name: name, summary: "Python plugin", url: url))
            }
        }
        plugins = found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func run(_ plugin: DolphyPythonPlugin) {
        guard !isRunning else { return }
        isRunning = true
        output = "Starting embedded Python…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            var startError: NSError?
            guard DolphyPythonRuntime.start(withError: &startError) else {
                DispatchQueue.main.async {
                    self.runtimeAvailable = false
                    self.output = startError?.localizedDescription ?? "Python runtime unavailable."
                    self.isRunning = false
                }
                return
            }
            guard let source = try? String(contentsOf: plugin.url, encoding: .utf8) else {
                DispatchQueue.main.async { self.output = "Could not read Python plugin."; self.isRunning = false }
                return
            }
            var runError: NSError?
            let result = DolphyPythonRuntime.runSource(source, error: &runError)
            DispatchQueue.main.async {
                self.runtimeAvailable = true
                self.output = runError?.localizedDescription ?? (result.isEmpty ? "Plugin finished without output." : result)
                self.isRunning = false
            }
        }
    }
}

struct PythonPluginsView: View {
    @StateObject private var engine = PythonPluginEngine.shared
    @State private var showImporter = false
    @State private var packageName = "requests"
    @State private var packageDetails = "PyPI lookup checks metadata only; installation requires an iOS-compatible build."
    @State private var isLookingUp = false

    private func lookupPackage() {
        let safeName = packageName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !safeName.isEmpty,
              safeName.range(of: "^[A-Za-z0-9_.-]+$", options: .regularExpression) != nil,
              let encoded = safeName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://pypi.org/pypi/\(encoded)/json") else { return }
        isLookingUp = true
        URLSession.shared.dataTask(with: url) { data, response, error in
            let result: String
            if let error { result = error.localizedDescription }
            else if let http = response as? HTTPURLResponse, http.statusCode == 404 { result = "Package not found on PyPI." }
            else if let data,
                    let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                    let info = root["info"] as? [String: Any] {
                let version = info["version"] as? String ?? "unknown"
                let summary = info["summary"] as? String ?? "No summary"
                result = "\(safeName) · \(version)\n\(summary)\nMetadata only — not installed."
            } else { result = "Could not read PyPI metadata." }
            DispatchQueue.main.async { self.packageDetails = result; self.isLookingUp = false }
        }.resume()
    }

    private func importPlugin(_ url: URL) {
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        do {
            let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("PythonPlugins", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let destination = directory.appendingPathComponent(url.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: url, to: destination)
            engine.reload()
        } catch {
            engine.report("Plugin import failed: \(error.localizedDescription)")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Python Runtime", systemImage: "curlybraces")
                    .font(.headline)
                Spacer()
                StatusPill(text: engine.runtimeAvailable ? "Ready" : "Embedded", active: engine.runtimeAvailable)
            }
            Text("CPython 3.13 · iOS embedded runtime · Python plugins")
                .font(.caption).foregroundStyle(.white.opacity(0.55))
            HStack {
                Button { engine.reload() } label: {
                    Label("Rescan", systemImage: "arrow.clockwise").font(.caption.weight(.semibold))
                }
                Button { showImporter = true } label: {
                    Label("Import .py", systemImage: "square.and.arrow.down").font(.caption.weight(.semibold))
                }
                Spacer()
                if engine.isRunning { ProgressView().tint(DolphyTheme.accent) }
            }
            if engine.plugins.isEmpty {
                Text("No .py plugins found. Add scripts to Documents/PythonPlugins.")
                    .font(.caption).foregroundStyle(.white.opacity(0.5))
            }
            ForEach(engine.plugins) { plugin in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(plugin.name).font(.footnote.weight(.semibold))
                        Text(plugin.url.lastPathComponent).font(.caption2).foregroundStyle(.white.opacity(0.45))
                    }
                    Spacer()
                    Button("Run") { engine.run(plugin) }
                        .font(.caption.weight(.semibold)).disabled(engine.isRunning)
                }
            }
            Divider().overlay(.white.opacity(0.1))
            VStack(alignment: .leading, spacing: 5) {
                Text("Package Providers").font(.caption.weight(.semibold))
                Label("Dolphy Bundled Packages · Offline", systemImage: "checkmark.circle.fill")
                    .font(.caption2).foregroundStyle(.green)
                HStack {
                    TextField("PyPI package name", text: $packageName)
                        .textFieldStyle(.roundedBorder).textInputAutocapitalization(.never)
                    Button { lookupPackage() } label: {
                        if isLookingUp { ProgressView() } else { Text("Lookup") }
                    }.disabled(isLookingUp)
                }
                Text(packageDetails).font(.caption2).foregroundStyle(.white.opacity(0.6))
                Label("Mobile Forge · iOS native wheels at build time", systemImage: "hammer")
                    .font(.caption2).foregroundStyle(.white.opacity(0.6))
                Text("Bundled: requests, httpx, qrcode, packaging, python-dateutil")
                    .font(.caption2).foregroundStyle(.white.opacity(0.45))
            }

            Text(engine.output)
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.white.opacity(0.7))
                .textSelection(.enabled)
        }
        .onAppear { engine.reload() }
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [UTType(filenameExtension: "py") ?? .plainText],
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { urls.forEach(importPlugin) }
        }
    }
}
