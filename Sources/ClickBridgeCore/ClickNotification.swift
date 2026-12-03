import Foundation

/// Digital button names from TrainerHUD's Ride bitmap, with Click V2 shift labels.
public enum ClickButton: UInt32, CaseIterable, Sendable {
    case left = 0x0001
    case up = 0x0002
    case right = 0x0004
    case down = 0x0008
    case a = 0x0010
    case b = 0x0020
    case y = 0x0040
    case z = 0x0080
    case leftMinus = 0x0100
    case shiftDownLeft = 0x0200
    case powerUpLeft = 0x0400
    case onOffLeft = 0x0800
    case rightPlus = 0x1000
    case shiftDownRight = 0x2000
    case powerUpRight = 0x4000
    case onOffRight = 0x8000

    var side: ClickSide {
        switch self {
        case .left, .up, .right, .down, .leftMinus, .shiftDownLeft, .powerUpLeft, .onOffLeft:
            return .left
        case .a, .b, .y, .z, .rightPlus, .shiftDownRight, .powerUpRight, .onOffRight:
            return .right
        }
    }
}

struct ClickNotification {
    let pressed: Set<ClickButton>

    init?(_ packet: Data) {
        guard packet.first == 0x23 else { return nil }

        var cursor = packet.index(after: packet.startIndex)
        var bitmap: UInt32?
        while cursor < packet.endIndex {
            guard let key = Self.readVarint(packet, cursor: &cursor),
                  (1...0x1FFF_FFFF).contains(key >> 3) else { return nil }

            if key == 0x08 {
                guard let value = Self.readVarint(packet, cursor: &cursor),
                      let bits = UInt32(exactly: value) else { return nil }
                bitmap = bits
                continue
            }

            let remaining = UInt64(packet.endIndex - cursor)
            let length: UInt64
            switch key & 7 {
            case 0:
                guard Self.readVarint(packet, cursor: &cursor) != nil else { return nil }
                continue
            case 1:
                length = 8
            case 2:
                guard let size = Self.readVarint(packet, cursor: &cursor),
                      size <= UInt64(packet.endIndex - cursor) else { return nil }
                cursor += Int(size)
                continue
            case 5:
                length = 4
            default:
                return nil
            }
            guard length <= remaining else { return nil }
            cursor += Int(length)
        }

        guard let bitmap else { return nil }
        pressed = Set(ClickButton.allCases.filter { bitmap & $0.rawValue == 0 })
    }

    private static func readVarint(_ packet: Data, cursor: inout Data.Index) -> UInt64? {
        var result: UInt64 = 0
        for shift in stride(from: 0, through: 63, by: 7) {
            guard cursor < packet.endIndex else { return nil }
            let byte = packet[cursor]
            cursor += 1
            guard shift < 63 || byte <= 1 else { return nil }
            result |= UInt64(byte & 0x7F) << shift
            if byte < 0x80 { return result }
        }
        return nil
    }
}
