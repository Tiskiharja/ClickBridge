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

        let invalid: [(Data, OpenBikeControlReader.Failure)] = [
            (Data([1, 1, 1]), .unexpectedType),
            (Data([4, 2, 0]), .unsupportedVersion),
            (Data([4, 1, 33]), .invalidAppInfo),
            (Data([4, 1, 1, 0xFF, 0, 0]), .invalidAppInfo),
            (Data([4, 1, 0, 0, 2, 1]), .incompleteMessage),
            (Data([3, 1]), .incompleteMessage)
        ]
        for (frame, expected) in invalid {
            var reader = OpenBikeControlReader()
            do {
                _ = try reader.receive(frame)
                try reader.finish()
                check(false, "reject \(expected)")
            } catch let error as OpenBikeControlReader.Failure {
                check(error == expected, "reject \(expected)")
            }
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
