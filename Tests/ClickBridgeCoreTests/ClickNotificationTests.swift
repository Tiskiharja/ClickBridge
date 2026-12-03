import Foundation
#if !CLICKBRIDGE_STANDALONE_TESTS
import XCTest
@testable import ClickBridgeCore
#endif

enum ClickNotificationFixtures {
    static let cases: [(String, [UInt8], Set<ClickButton>?)] = [
        ("upstream D-pad left", [0x23, 8, 0xFE, 0xFF, 0xFF, 0xFF, 0x0F, 0x1A, 4, 8, 0, 0x10, 0], [.left]),
        ("upstream idle", [0x23, 8, 0xFF, 0xFF, 0xFF, 0xFF, 0x0F, 0x1A, 4, 8, 0, 0x10, 0], []),
        ("upstream right plus", [0x23, 8, 0xFF, 0xDF, 0xFF, 0xFF, 0x0F], [.rightPlus]),
        ("upstream left minus", [0x23, 8, 0xFF, 0xFD, 0xFF, 0xFF, 0x0F], [.leftMinus]),
        ("upstream B", [0x23, 8, 0xDF, 0xFF, 0xFF, 0xFF, 0x0F, 0x1A, 4, 8, 1, 0x10, 0], [.b]),
        ("simultaneous", [0x23, 8, 0xDF, 0xDF, 0xFF, 0xFF, 0x0F], [.rightPlus, .b]),
        ("other opcode", [0x15, 8, 1], nil),
        ("missing bitmap", [0x23, 0x1A, 0], nil),
        ("truncated varint", [0x23, 8, 0xFF], nil),
        ("overflowing bitmap", [0x23, 8, 0x80, 0x80, 0x80, 0x80, 0x10], nil),
        ("truncated trailing field", [0x23, 8, 0, 0x1A, 2, 0], nil),
        ("zero field number", [0x23, 8, 0, 0, 0], nil),
        ("overflowing varint", [0x23, 8] + Array(repeating: 0xFF, count: 9) + [2], nil)
    ]

    static func decode(_ bytes: [UInt8]) -> Set<ClickButton>? {
        ClickNotification(Data([0] + bytes).dropFirst())?.pressed
    }
}

#if !CLICKBRIDGE_STANDALONE_TESTS
final class ClickNotificationTests: XCTestCase {
    func testClickV2Notifications() {
        for (name, bytes, expected) in ClickNotificationFixtures.cases {
            XCTAssertEqual(ClickNotificationFixtures.decode(bytes), expected, name)
        }
    }
}
#endif
