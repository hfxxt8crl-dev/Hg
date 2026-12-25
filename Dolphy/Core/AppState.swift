import Foundation
import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
    var swiftUIValue: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum DolphyTab: Hashable {
    case infrared, bluetooth, nfc, network, tools, settings
}

struct IRFavorite: Codable, Hashable, Identifiable {
    var id: String { "\(category)/\(brand)/\(model)/\(command)" }
    var category: String
    var brand: String
    var model: String
    var command: String
    var frequency: Int
    var raw: [Int]
}

final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var appearance: AppearanceMode = .system { didSet { persist() } }
    @Published var hapticsEnabled: Bool = true { didSet { persist() } }
    @Published var selectedTab: DolphyTab = .infrared
    @Published var toast: String? = nil

    @Published var irFavorites: [IRFavorite] = []
    @Published var recentCommands: [IRFavorite] = []
    @Published var nfcHistory: [NFCHistoryEntry] = []

    private let defaults = UserDefaults.standard
    private let favoritesKey = "dolphy.ir.favorites"
    private let recentsKey = "dolphy.ir.recents"
    private let nfcKey = "dolphy.nfc.history"

    private init() {}

    func bootstrap() {
        load()
        registerDefaults()
    }

    private func registerDefaults() {
        defaults.register(defaults: [
            "dolphy.ir.favorites": [],
            "dolphy.ir.recents": [],
            "dolphy.nfc.history": []
        ])
    }

    private func persist() {
        defaults.set(appearance.rawValue, forKey: "dolphy.appearance")
        defaults.set(hapticsEnabled, forKey: "dolphy.haptics")
    }

    func load() {
        if let raw = defaults.string(forKey: "dolphy.appearance"),
           let mode = AppearanceMode(rawValue: raw) {
            appearance = mode
        }
        hapticsEnabled = defaults.object(forKey: "dolphy.haptics") as? Bool ?? true
        irFavorites = decode([IRFavorite].self, key: favoritesKey) ?? []
        recentCommands = decode([IRFavorite].self, key: recentsKey) ?? []
        nfcHistory = decode([NFCHistoryEntry].self, key: nfcKey) ?? []
    }

    private func decode<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func encode<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private func syncWidget() {
        let suite = UserDefaults(suiteName: "group.com.dolphy.app")
        suite?.set(irFavorites.count, forKey: "widget.favorites")
        suite?.set(recentCommands.count, forKey: "widget.recents")
    }

    func toggleFavorite(_ fav: IRFavorite) {
        if let index = irFavorites.firstIndex(where: { $0.id == fav.id }) {
            irFavorites.remove(at: index)
            showToast("Removed from favorites")
        } else {
            irFavorites.append(fav)
            showToast("Saved to favorites")
        }
        encode(irFavorites, key: favoritesKey)
        syncWidget()
    }

    func isFavorite(_ fav: IRFavorite) -> Bool {
        irFavorites.contains { $0.id == fav.id }
    }

    func markSent(_ fav: IRFavorite) {
        recentCommands.removeAll { $0.id == fav.id }
        recentCommands.insert(fav, at: 0)
        if recentCommands.count > 40 { recentCommands.removeLast(recentCommands.count - 40) }
        encode(recentCommands, key: recentsKey)
        syncWidget()
    }

    func addNFCHistory(_ entry: NFCHistoryEntry) {
        nfcHistory.insert(entry, at: 0)
        if nfcHistory.count > 200 { nfcHistory.removeLast(nfcHistory.count - 200) }
        encode(nfcHistory, key: nfcKey)
    }

    func showToast(_ text: String) {
        toast = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if toast == text { toast = nil }
        }
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "dolphy" else { return }
        switch url.host {
        case "infrared": selectedTab = .infrared
        case "bluetooth": selectedTab = .bluetooth
        case "nfc": selectedTab = .nfc
        case "network": selectedTab = .network
        case "tools": selectedTab = .tools
        case "settings": selectedTab = .settings
        default: break
        }
    }
}
