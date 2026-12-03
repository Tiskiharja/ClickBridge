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

/// Decodes only app-to-device messages. The device emits button and status messages.
struct OpenBikeControlReader {
    enum Message: Equatable {
        case haptic
        case appInfo(OpenBikeControlAppInfo)
    }

    enum Failure: Error, Equatable {
        case unexpectedType
        case unsupportedVersion
        case invalidAppInfo
        case incompleteMessage
    }

    private var bytes: [UInt8] = []

    mutating func receive(_ data: Data) throws -> [Message] {
        bytes.append(contentsOf: data)
        var messages: [Message] = []
        var cursor = 0

        records: while cursor < bytes.count {
            switch bytes[cursor] {
            case 0x03:
                guard bytes.count - cursor >= 4 else { break records }
                messages.append(.haptic)
                cursor += 4
            case 0x04:
                guard let info = try readAppInfo(at: &cursor) else { break records }
                messages.append(.appInfo(info))
            default:
                throw Failure.unexpectedType
            }
        }

        bytes.removeFirst(cursor)
        return messages
    }

    func finish() throws {
        if !bytes.isEmpty { throw Failure.incompleteMessage }
    }

    private func readAppInfo(at cursor: inout Int) throws -> OpenBikeControlAppInfo? {
        guard bytes.count - cursor >= 3 else { return nil }
        guard bytes[cursor + 1] == 1 else { throw Failure.unsupportedVersion }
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
        guard length <= 32 else { throw Failure.invalidAppInfo }
        let start = index + 1
        let end = start + length
        guard end <= bytes.count else { return nil }
        guard let string = String(bytes: bytes[start..<end], encoding: .utf8) else {
            throw Failure.invalidAppInfo
        }
        index = end
        return string
    }
}

struct OpenBikeControlClientState {
    private var appInfo: OpenBikeControlAppInfo?
    private var pressed: Set<OpenBikeControlShift> = []

    mutating func apply(_ message: OpenBikeControlReader.Message) -> [Data] {
        guard case let .appInfo(info) = message else { return [] }
        appInfo = info
        return OpenBikeControlShift.allCases.compactMap { shift in
            guard !info.supports(shift) else { return nil }
            return button(shift, pressed: false)
        }
    }

    mutating func button(_ shift: OpenBikeControlShift, pressed isPressed: Bool) -> Data? {
        if isPressed {
            guard appInfo?.supports(shift) != false, pressed.insert(shift).inserted else { return nil }
        } else {
            guard pressed.remove(shift) != nil else { return nil }
        }
        return OpenBikeControl.button(shift, pressed: isPressed)
    }
}
