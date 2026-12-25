import Foundation

enum IRPayloadKind: String, Codable {
    case raw
    case parsed
}

struct IRCommand: Codable, Hashable, Identifiable {
    var id: String { name + "|" + String(frequency) + "|" + String(raw.count) }
    var name: String
    var kind: IRPayloadKind
    var frequency: Int
    var dutyCycle: Double
    var raw: [Int]

    var protocolName: String? = nil
    var address: UInt32? = nil
    var command: UInt32? = nil

    var prettyFrequency: String { "\(frequency / 1000) kHz" }
}

struct IRRemoteFile: Identifiable, Hashable {
    var id: String { path }
    var path: String
    var category: String
    var brand: String
    var model: String
    var url: URL
    var commandCount: Int = 0
}

struct IRBrandGroup: Identifiable, Hashable {
    var id: String { "\(category)/\(brand)" }
    var category: String
    var brand: String
    var models: [IRRemoteFile]
}
