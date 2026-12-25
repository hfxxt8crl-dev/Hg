import Foundation

/// Index of the bundled Flipper-IRDB tree (Resources/IRDB/<Category>/<Brand>/<Model>.ir).
final class IRLibrary: ObservableObject {
    static let shared = IRLibrary()

    @Published private(set) var groups: [IRBrandGroup] = []
    @Published private(set) var isLoaded = false
    @Published private(set) var fileCount = 0
    @Published var searchText: String = ""

    private var commandCache: [String: [IRCommand]] = [:]
    private let queue = DispatchQueue(label: "dolphy.ir.index", qos: .userInitiated)

    private init() {}

    func loadIfNeeded() {
        guard !isLoaded else { return }
        queue.async { [weak self] in
            guard let self else { return }
            let index = self.buildIndex()
            DispatchQueue.main.async {
                self.groups = index
                self.fileCount = index.reduce(0) { $0 + $1.models.count }
                self.isLoaded = true
            }
        }
    }

    private func buildIndex() -> [IRBrandGroup] {
        let fm = FileManager.default
        guard let root = Bundle.main.url(forResource: "IRDB", withExtension: nil) else { return [] }
        var result: [IRBrandGroup] = []

        let categories = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        for categoryURL in categories.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard isDirectory(categoryURL) else { continue }
            let category = categoryURL.lastPathComponent
            let brands = (try? fm.contentsOfDirectory(at: categoryURL, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
            for brandURL in brands.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard isDirectory(brandURL) else { continue }
                let brand = brandURL.lastPathComponent
                var models: [IRRemoteFile] = []
                collectModels(in: brandURL, category: category, brand: brand, into: &models)
                if !models.isEmpty {
                    result.append(IRBrandGroup(category: category, brand: brand, models: models))
                }
            }
        }
        return result
    }

    private func collectModels(in url: URL, category: String, brand: String, into models: inout [IRRemoteFile]) {
        let fm = FileManager.default
        let children = (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        for child in children {
            if isDirectory(child) {
                collectModels(in: child, category: category, brand: brand, into: &models)
            } else if child.pathExtension.lowercased() == "ir" {
                models.append(IRRemoteFile(
                    path: "\(category)/\(brand)/\(child.deletingPathExtension().lastPathComponent)",
                    category: category,
                    brand: brand,
                    model: child.deletingPathExtension().lastPathComponent,
                    url: child
                ))
            }
        }
    }

    private func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
    }

    func commands(for file: IRRemoteFile) -> [IRCommand] {
        if let cached = commandCache[file.path] { return cached }
        let parsed = IRParser.parse(url: file.url)
        commandCache[file.path] = parsed
        return parsed
    }

    var categories: [String] {
        Array(Set(groups.map { $0.category })).sorted()
    }

    func brands(in category: String) -> [String] {
        groups.filter { $0.category == category }.map { $0.brand }.sorted()
    }

    func models(category: String, brand: String) -> [IRRemoteFile] {
        groups.first { $0.category == category && $0.brand == brand }?.models.sorted { $0.model < $1.model } ?? []
    }

    var searchResults: [IRRemoteFile] {
        let needle = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return [] }
        return groups.flatMap { $0.models }.filter {
            $0.model.lowercased().contains(needle) ||
            $0.brand.lowercased().contains(needle) ||
            $0.category.lowercased().contains(needle)
        }
    }
}
