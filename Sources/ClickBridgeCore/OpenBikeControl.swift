import Foundation

public enum OpenBikeControlShift: UInt8, CaseIterable, Sendable {
    case up = 0x01
    case down = 0x02
}

enum OpenBikeControl {
    static let serviceType = "_openbikecontrol._tcp"
    static let serviceUUID = "d273f680-d548-419d-b9d1-fa0472345229"

    static func txtRecord(id: UUID) -> [String: String] {
        [
            "version": "1",
            "id": id.uuidString.lowercased(),
            "name": "ClickBridge",
            "service-uuids": serviceUUID,
            "manufacturer": "ClickBridge",
            "model": "ClickBridge"
        ]
    }

    static func status(ready: Bool) -> Data { Data([0x02, 0xFF, ready ? 1 : 0]) }

    static func button(_ shift: OpenBikeControlShift, pressed: Bool) -> Data {
        Data([0x01, shift.rawValue, pressed ? 1 : 0])
    }
}

struct OpenBikeControlAppInfo: Equatable {
    let id: String
    let version: String
    let buttonIDs: Set<UInt8>

    func supports(_ shift: OpenBikeControlShift) -> Bool {
        buttonIDs.isEmpty || buttonIDs.contains(shift.rawValue)
    }
}

/// Parse failures contain framing metadata only.
public enum OpenBikeControlInputError: Error, Equatable, Sendable {
    case unexpectedType(UInt8, offset: UInt64)
    case unsupportedVersion(UInt8)
    case invalidAppInfoLength(Int)
    case invalidAppInfoUTF8
    case incompleteMessage(type: UInt8, bufferedBytes: Int)
}

/// Decodes only app-to-device messages. The device emits button and status messages.
struct OpenBikeControlReader {
    enum Message: Equatable {
        case haptic
        case appInfo(OpenBikeControlAppInfo)
    }

    private var bytes: [UInt8] = []
    private var streamOffset: UInt64 = 0

    mutating func receive(_ data: Data) throws -> [Message] {
        bytes.append(contentsOf: data)
        var messages: [Message] = []
        var cursor = 0

        records: while cursor < bytes.count {
            switch bytes[cursor] {
            case 0x00:
                // MyWhoosh sent this at the start of the stream and after app-info.
                cursor += 1
            case 0x03:
                guard bytes.count - cursor >= 4 else { break records }
                messages.append(.haptic)
                cursor += 4
            case 0x04:
                guard let info = try readAppInfo(at: &cursor) else { break records }
                messages.append(.appInfo(info))
            default:
                throw OpenBikeControlInputError.unexpectedType(bytes[cursor], offset: streamOffset + UInt64(cursor))
            }
        }

        bytes.removeFirst(cursor)
        streamOffset += UInt64(cursor)
        return messages
    }

    func finish() throws {
        if let type = bytes.first {
            throw OpenBikeControlInputError.incompleteMessage(type: type, bufferedBytes: bytes.count)
        }
    }

    private func readAppInfo(at cursor: inout Int) throws -> OpenBikeControlAppInfo? {
        guard bytes.count - cursor >= 3 else { return nil }
        let versionByte = bytes[cursor + 1]
        guard versionByte == 1 else { throw OpenBikeControlInputError.unsupportedVersion(versionByte) }
        var index = cursor + 2
        guard let id = try readString(at: &index),
              let version = try readString(at: &index), index < bytes.count else { return nil }
        let count = Int(bytes[index])
        let firstButton = index + 1
        let end = firstButton + count
        guard end <= bytes.count else { return nil }
        cursor = end
        return OpenBikeControlAppInfo(id: id, version: version, buttonIDs: Set(bytes[firstButton..<end]))
    }

    private func readString(at index: inout Int) throws -> String? {
        guard index < bytes.count else { return nil }
        let length = Int(bytes[index])
        guard length <= 32 else { throw OpenBikeControlInputError.invalidAppInfoLength(length) }
        let start = index + 1
        let end = start + length
        guard end <= bytes.count else { return nil }
        guard let string = String(bytes: bytes[start..<end], encoding: .utf8) else {
            throw OpenBikeControlInputError.invalidAppInfoUTF8
        }
        index = end
        return string
    }
}

enum OpenBikeControlShiftSource: Hashable {
    case synthetic, left, right
}

struct OpenBikeControlClientState {
    private var appInfo: OpenBikeControlAppInfo?
    private var held: [OpenBikeControlShift: Set<OpenBikeControlShiftSource>] = [:]

    mutating func apply(_ message: OpenBikeControlReader.Message) -> [Data] {
        guard case let .appInfo(info) = message else { return [] }
        appInfo = info
        return OpenBikeControlShift.allCases.compactMap { shift in
            guard !info.supports(shift), held.removeValue(forKey: shift) != nil else { return nil }
            return OpenBikeControl.button(shift, pressed: false)
        }
    }

    mutating func button(_ shift: OpenBikeControlShift, pressed: Bool,
                         source: OpenBikeControlShiftSource = .synthetic) -> Data? {
        if pressed {
            guard appInfo?.supports(shift) != false else { return nil }
            let wasHeld = held[shift] != nil
            held[shift, default: []].insert(source)
            guard !wasHeld else { return nil }
        } else {
            guard held[shift]?.remove(source) != nil, held[shift]?.isEmpty == true else { return nil }
            held.removeValue(forKey: shift)
        }
        return OpenBikeControl.button(shift, pressed: pressed)
    }
}
