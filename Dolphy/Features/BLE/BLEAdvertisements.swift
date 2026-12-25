import Foundation

struct BLEAdvertisement {
    var serviceUUIDs: [String]
    var manufacturerData: Data?
    var localName: String?
    var title: String
}

/// Builds the advertisement payloads that the Android build ships
/// (Apple Continuity, Fast Pair, Easy Setup, Swift Pair, Vivo, Xiaomi, iBeacon, Tracker).
enum BLEAdvertisementBuilder {

    static let appleContinuityUUID = "D06162C5-3D5B-4F0F-9F4E-3F6C5F1C1A10"
    static let fastPairUUID = "FE2C"
    static let easySetupUUID = "FE2D"
    static let swiftPairUUID = "0000180A-0000-1000-8000-00805F9B34FB"

    // MARK: Apple Continuity family

    static func appleContinuity(kind: AppleContinuity, bytes: [UInt8]? = nil) -> BLEAdvertisement {
        var payload: [UInt8] = [0x4C, 0x00, 0x02, 0x15, 0x00]
        switch kind {
        case .nearbyInfo:
            payload = [0x4C, 0x00, 0x10, 0x05, 0x02]
        case .airPods:
            payload = [0x4C, 0x00, 0x07, 0x19, 0x01, 0x02, 0x03]
        case .airTag:
            payload = [0x4C, 0x00, 0x12, 0x19, 0x00]
        case .homeKit:
            payload = [0x4C, 0x00, 0x06, 0x2D, 0x01]
        case .handoff:
            payload = [0x4C, 0x00, 0x0C, 0x0E, 0x01]
        case .airDrop:
            payload = [0x4C, 0x00, 0x05, 0x12, 0x01]
        }
        if let bytes { payload.append(contentsOf: bytes) }
        return BLEAdvertisement(serviceUUIDs: [appleContinuityUUID],
                                manufacturerData: Data(payload),
                                title: "Apple \(kind.title)")
    }

    static func fastPair(modelId: UInt32, txPower: UInt8 = 0x00) -> BLEAdvertisement {
        var payload: [UInt8] = [0x06, 0x03, 0x03]
        payload.append(UInt8((modelId >> 16) & 0xFF))
        payload.append(UInt8((modelId >> 8) & 0xFF))
        payload.append(UInt8(modelId & 0xFF))
        payload.append(txPower)
        return BLEAdvertisement(serviceUUIDs: [fastPairUUID],
                                manufacturerData: Data([0x06, 0x00] + payload),
                                title: "Fast Pair 0x\(String(modelId, radix: 16))")
    }

    static func easySetup() -> BLEAdvertisement {
        let payload: [UInt8] = [0x0D, 0x00, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
        return BLEAdvertisement(serviceUUIDs: [easySetupUUID],
                                manufacturerData: Data(payload),
                                title: "Google Easy Setup")
    }

    static func swiftPair() -> BLEAdvertisement {
        let payload: [UInt8] = [0x06, 0x00, 0x03, 0x00]
        return BLEAdvertisement(serviceUUIDs: [swiftPairUUID],
                                manufacturerData: Data(payload),
                                title: "Microsoft Swift Pair")
    }

    static func vivo() -> BLEAdvertisement {
        let payload: [UInt8] = [0xAA, 0x01, 0x00, 0x00, 0x00]
        return BLEAdvertisement(serviceUUIDs: ["FE07"], manufacturerData: Data(payload), title: "Vivo Quick")
    }

    static func xiaomi() -> BLEAdvertisement {
        let payload: [UInt8] = [0xFE, 0x2C, 0x12, 0x34, 0x56, 0x78]
        return BLEAdvertisement(serviceUUIDs: ["FE95"], manufacturerData: Data(payload), title: "Xiaomi Quick Connect")
    }

    static func iBeacon(uuid: UUID, major: UInt16, minor: UInt16) -> BLEAdvertisement {
        var payload: [UInt8] = [0x4C, 0x00, 0x02, 0x15]
        payload.append(contentsOf: withUnsafeBytes(of: uuid.uuid) { Array($0) })
        payload.append(UInt8(major >> 8)); payload.append(UInt8(major & 0xFF))
        payload.append(UInt8(minor >> 8)); payload.append(UInt8(minor & 0xFF))
        payload.append(0xC5)
        return BLEAdvertisement(serviceUUIDs: [], manufacturerData: Data(payload), title: "iBeacon")
    }

    static func tracker(tag: UInt8) -> BLEAdvertisement {
        let payload: [UInt8] = [0x4C, 0x00, 0x12, 0x19, tag, 0x00, 0x00]
        return BLEAdvertisement(serviceUUIDs: [appleContinuityUUID],
                                manufacturerData: Data(payload), title: "Tracker \(tag)")
    }

    /// Full catalogue used by the spam runtime, mirroring the Android modes.
    static func catalogue() -> [BLEAdvertisement] {
        var list: [BLEAdvertisement] = []
        for kind in AppleContinuity.allCases { list.append(appleContinuity(kind: kind)) }
        for model in [0x0000C1, 0x718FA4, 0xCD8256, 0xF00000, 0x9C0E1A] {
            list.append(fastPair(modelId: UInt32(model)))
        }
        list.append(easySetup())
        list.append(swiftPair())
        list.append(vivo())
        list.append(xiaomi())
        list.append(iBeacon(uuid: UUID(uuidString: "E2C56DB5-DFFB-48D2-B060-D0F5A71096E0")!, major: 1, minor: 1))
        for tag in UInt8(1)...UInt8(5) { list.append(tracker(tag: tag)) }
        return list
    }
}

enum AppleContinuity: String, CaseIterable {
    case nearbyInfo, airPods, airTag, homeKit, handoff, airDrop

    var title: String {
        switch self {
        case .nearbyInfo: return "Nearby Info"
        case .airPods: return "AirPods"
        case .airTag: return "AirTag"
        case .homeKit: return "HomeKit"
        case .handoff: return "Handoff"
        case .airDrop: return "AirDrop"
        }
    }
}
