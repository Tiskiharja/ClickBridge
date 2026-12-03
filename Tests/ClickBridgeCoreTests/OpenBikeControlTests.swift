import Foundation
#if !CLICKBRIDGE_STANDALONE_TESTS
import XCTest
@testable import ClickBridgeCore
#endif

enum OpenBikeControlFixtures {
    private static let appInfo = Data([4, 1, 5] + Array("zwift".utf8) + [5] + Array("1.2.0".utf8) + [2, 1, 2])

    static func run(check: (Bool, String) -> Void) throws {
        let haptic = Data([3, 1, 0, 0])
        let messages: [OpenBikeControlReader.Message] = [
            .appInfo(.init(id: "zwift", version: "1.2.0", buttonIDs: [1, 2])),
            .haptic
        ]
        let stream = appInfo + haptic
        for split in 0...stream.count {
            var reader = OpenBikeControlReader()
            let first = try reader.receive(stream.prefix(split))
            let second = try reader.receive(stream.dropFirst(split))
            try reader.finish()
            check(first + second == messages, "TCP split at byte \(split)")
        }
        var reader = OpenBikeControlReader()
        let bytewise = try stream.flatMap { try reader.receive(Data([$0])) }
        try reader.finish()
        check(bytewise == messages, "bytewise input")
        let emptyInfo = try reader.receive(Data([4, 1, 0, 0, 0]))
        check(emptyInfo == [.appInfo(.init(id: "", version: "", buttonIDs: []))], "empty fields")

        let invalid: [(Data, OpenBikeControlInputError)] = [
            (Data([1, 1, 1]), .unexpectedType(1, offset: 0)),
            (Data([4, 2, 0]), .unsupportedVersion(2)),
            (Data([4, 1, 33]), .invalidAppInfoLength(33)),
            (Data([4, 1, 1, 0xFF, 0, 0]), .invalidAppInfoUTF8),
            (Data([4, 1, 0, 0, 2, 1]), .incompleteMessage(type: 4, bufferedBytes: 6)),
            (Data([3, 1]), .incompleteMessage(type: 3, bufferedBytes: 2))
        ]
        for (frame, expected) in invalid {
            var reader = OpenBikeControlReader()
            do {
                _ = try reader.receive(frame)
                try reader.finish()
                check(false, "reject \(expected)")
            } catch let error as OpenBikeControlInputError {
                check(error == expected, "reject \(expected)")
            }
        }

        var compatibilityReader = OpenBikeControlReader()
        let leadingZero = try compatibilityReader.receive(Data([0]))
        let infoAndZero = try compatibilityReader.receive(Data([0]) + appInfo + Data([0]))
        let standaloneZero = try compatibilityReader.receive(Data([0]))
        let hapticAfterZero = try compatibilityReader.receive(haptic + Data([0]))
        try compatibilityReader.finish()
        check(leadingZero.isEmpty, "accept standalone zero at start of stream")
        check(infoAndZero == Array(messages.prefix(1)), "accept zero before and after app-info in one read")
        check(standaloneZero.isEmpty, "accept standalone zero without producing a message")
        check(hapticAfterZero == [.haptic], "preserve haptic parsing after zero bytes")

        var offsetReader = OpenBikeControlReader()
        _ = try offsetReader.receive(Data([0]) + appInfo.prefix(2))
        _ = try offsetReader.receive(appInfo.dropFirst(2))
        do {
            _ = try offsetReader.receive(Data([0]) + haptic + Data([0xFE]))
            check(false, "reject unexpected type after valid records")
        } catch let error as OpenBikeControlInputError {
            check(error == .unexpectedType(0xFE, offset: UInt64(stream.count + 2)),
                  "report stream offset across reads and ignored bytes")
        }

        var client = OpenBikeControlClientState()
        check(OpenBikeControl.status(ready: true) == Data([2, 0xFF, 1]), "initial status")
        check(client.button(.down, pressed: true) == Data([1, 2, 1]), "unadvertised capabilities allow shift")
        check(client.button(.down, pressed: true) == nil, "suppress duplicate press")
        check(client.apply(.haptic).isEmpty, "ignore haptic")
        let restricted = OpenBikeControlReader.Message.appInfo(.init(id: "test", version: "", buttonIDs: [1, 0xF5]))
        check(client.apply(restricted) == [Data([1, 2, 0])], "release on capability removal")
        check(client.button(.down, pressed: true) == nil, "suppress unsupported shift")
        check(client.button(.up, pressed: true) == Data([1, 1, 1]), "allow supported shift")
        check(client.button(.up, pressed: false) == Data([1, 1, 0]), "encode release")
        check(client.button(.up, pressed: false) == nil, "suppress orphan release")
        _ = client.apply(.appInfo(.init(id: "test", version: "", buttonIDs: [])))
        check(client.button(.down, pressed: true) == Data([1, 2, 1]), "zero button count allows all")
        client = OpenBikeControlClientState()
        check(client.button(.down, pressed: false) == nil, "no held state on a new client")
        check(client.button(.down, pressed: true, source: .right) == Data([1, 2, 1]), "right owns Shift Down")
        check(client.button(.down, pressed: true, source: .left) == nil, "overlapping down sources share one state")
        check(client.button(.down, pressed: false, source: .left) == nil, "left release preserves right hold")
        check(client.button(.down, pressed: false, source: .right) == Data([1, 2, 0]), "last source releases Shift Down")
        let txt = OpenBikeControl.txtRecord(id: UUID(uuidString: "01234567-89AB-CDEF-0123-456789ABCDEF")!)
        check(txt == [
            "version": "1", "id": "01234567-89ab-cdef-0123-456789abcdef", "name": "ClickBridge",
            "service-uuids": "d273f680-d548-419d-b9d1-fa0472345229", "manufacturer": "ClickBridge", "model": "ClickBridge"
        ], "specification TXT keys and values")
    }
}

#if !CLICKBRIDGE_STANDALONE_TESTS
final class OpenBikeControlTests: XCTestCase {
    func testProtocolRecords() throws {
        try OpenBikeControlFixtures.run { XCTAssertTrue($0, $1) }
    }
}
#endif
