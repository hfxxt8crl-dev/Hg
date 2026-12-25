import Foundation

/// Parser for the Flipper Zero `.ir` format (Flipper-IRDB compatible).
/// Handles both `type: raw` and `type: parsed` records, comments and CRLF.
enum IRParser {

    static func parse(url: URL) -> [IRCommand] {
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
        else { return [] }
        return parse(text: text)
    }

    static func parse(text: String) -> [IRCommand] {
        var commands: [IRCommand] = []
        var current: [String: String] = [:]

        func flush() {
            defer { current.removeAll() }
            guard let name = current["name"] else { return }
            let kind = IRPayloadKind(rawValue: current["type"]?.lowercased() ?? "raw") ?? .raw
            let freq = Int(current["frequency"] ?? "") ?? 38000
            let duty = Double(current["duty_cycle"] ?? "") ?? 0.33

            var timings: [Int] = []
            if let raw = current["data"] {
                timings = raw.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" || $0 == "," })
                    .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            } else if kind == .parsed {
                let proto = (current["protocol"] ?? "").uppercased()
                let address = Self.parseHexWord(current["address"])
                let cmd = Self.parseHexWord(current["command"])
                if let enc = ProtocolEncoder.encode(protocol: proto, address: address, command: cmd, frequency: freq) {
                    timings = enc
                }
            }
            guard !timings.isEmpty else { return }

            commands.append(IRCommand(
                name: name,
                kind: kind,
                frequency: freq,
                dutyCycle: duty,
                raw: timings,
                protocolName: current["protocol"]?.uppercased(),
                address: Self.parseHexWord(current["address"]),
                command: Self.parseHexWord(current["command"])
            ))
        }

        for rawLine in text.split(whereSeparator: { $0 == "\n" }) {
            let line = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: "\r\t "))
            if line.isEmpty { continue }
            if line.hasPrefix("#") { flush(); continue }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[line.startIndex..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if key == "name", current["name"] != nil { flush() }
            current[key] = value
        }
        flush()
        return commands
    }

    private static func parseHexWord(_ raw: String?) -> UInt32? {
        guard let raw = raw else { return nil }
        let cleaned = raw.replacingOccurrences(of: " ", with: "")
        return UInt32(cleaned, radix: 16)
    }
}
