import Foundation

/// Encodes well-known IR protocols into raw microsecond timings so that
/// `type: parsed` Flipper records can be transmitted by any raw sender.
enum ProtocolEncoder {

    static let tick: Int = 2649 // NEC carrier unit: 562.5us * ... kept as helper constant

    static func encode(protocol proto: String, address: UInt32?, command: UInt32?, frequency: Int) -> [Int]? {
        guard let address = address, let command = command else { return nil }
        switch proto {
        case "NEC", "NECX", "NEC42", "NEC42EXT":
            return nec(address: address, command: command)
        case "SAMSUNG32", "SAMSUNG":
            return samsung(address: address, command: command)
        case "RC5":
            return rc5(address: address, command: command)
        case "RC6":
            return rc6(address: address, command: command)
        case "SONY", "SIRC", "SIRC15", "SIRC20":
            return sony(address: address, command: command, bits: proto == "SIRC20" ? 20 : (proto == "SIRC15" ? 15 : 12))
        default:
            return nil
        }
    }

    // MARK: - NEC (9ms lead, 4.5ms space, 32 bits, 560us units, stop bit)

    static func nec(address: UInt32, command: UInt32) -> [Int] {
        var out: [Int] = [9000, 4500]
        let addressByte: UInt32 = address & 0xFF
        let invertedAddressByte: UInt32 = (~address) & 0xFF
        let commandByte: UInt32 = command & 0xFF
        let invertedCommandByte: UInt32 = (~command) & 0xFF
        let payload: UInt32 = addressByte
            | (invertedAddressByte << 8)
            | (commandByte << 16)
            | (invertedCommandByte << 24)
        for i in 0..<32 {
            let bit = (payload >> UInt32(i)) & 1
            out.append(560)
            out.append(bit == 1 ? 1690 : 560)
        }
        out.append(560)
        return out
    }

    // MARK: - Samsung 32 (4.5ms lead, 4.5ms space, 32 bits, 560us units)

    static func samsung(address: UInt32, command: UInt32) -> [Int] {
        var out: [Int] = [4500, 4500]
        let addressByte: UInt32 = address & 0xFF
        let commandByte: UInt32 = command & 0xFF
        let payload: UInt32 = addressByte
            | (addressByte << 8)
            | (commandByte << 16)
            | (commandByte << 24)
        for i in 0..<32 {
            let bit = (payload >> UInt32(i)) & 1
            out.append(560)
            out.append(bit == 1 ? 1690 : 560)
        }
        out.append(560)
        return out
    }

    // MARK: - RC5 (bi-phase, 889us half-bit, 14 bits)

    static func rc5(address: UInt32, command: UInt32) -> [Int] {
        let toggle: UInt32 = 0
        let value = (1 << 13) | ((toggle & 1) << 12) | ((address & 0x1F) << 7) | (command & 0x7F)
        var bits: [Bool] = []
        for i in stride(from: 13, through: 0, by: -1) { bits.append(((value >> UInt32(i)) & 1) == 1) }
        var out: [Int] = []
        var lastLevel = true // IR on
        for bit in bits {
            let firstHalf = bit
            if firstHalf != lastLevel { out.append(889) } else { out.append(889) }
            lastLevel = firstHalf
            _ = lastLevel
        }
        // Build proper biphase: on/off segments
        var timings: [Int] = []
        var level = false // start with space
        for bit in bits {
            let pattern: [Bool] = bit ? [true, false] : [false, true]
            for segment in pattern {
                if segment == level {
                    timings[timings.count - 1] += 889
                } else {
                    timings.append(889)
                    level = segment
                }
            }
        }
        if !level { timings.append(889) }
        return mergeLeadingSpace(timings)
    }

    // MARK: - RC6 (mode 0, 36kHz, 444us units)

    static func rc6(address: UInt32, command: UInt32) -> [Int] {
        let mode: UInt32 = 0
        let value = (mode << 17) | ((0 & 1) << 16) | ((address & 0xFF) << 8) | (command & 0xFF)
        var out: [Int] = [2666, 888]
        var bits: [Bool] = []
        for i in stride(from: 19, through: 0, by: -1) { bits.append(((value >> UInt32(i)) & 1) == 1) }
        var timings: [Int] = []
        var level = false
        for bit in bits {
            let pattern: [Bool] = bit ? [true, false] : [false, true]
            for seg in pattern {
                if seg == level { timings[timings.count - 1] += 444 }
                else { timings.append(444); level = seg }
            }
        }
        out.append(contentsOf: timings)
        return out
    }

    // MARK: - Sony SIRC (2.4ms lead, 600us gap, 600us/1200us bits)

    static func sony(address: UInt32, command: UInt32, bits: Int) -> [Int] {
        var out: [Int] = [2400, 600]
        let total = bits
        var value: UInt32 = command & 0x7F
        if total >= 12 { value |= (address & 0x1F) << 7 }
        if total >= 15 { value |= (command & 0x7F) << 12 }
        for i in 0..<total {
            let bit = (value >> UInt32(i)) & 1
            out.append(600)
            out.append(bit == 1 ? 1200 : 600)
        }
        return out
    }

    private static func mergeLeadingSpace(_ timings: [Int]) -> [Int] {
        guard let first = timings.first else { return timings }
        if first == 889 { return Array(timings.dropFirst()) }
        return timings
    }
}
