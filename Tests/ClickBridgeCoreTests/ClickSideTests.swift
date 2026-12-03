import Foundation
#if !CLICKBRIDGE_STANDALONE_TESTS
import XCTest
@testable import ClickBridgeCore
#endif

private struct AdvertisementCase {
    let name: String
    let bytes: Data
    let expected: ClickSide?

    var actual: ClickSide? { ClickSide(manufacturerData: bytes) }

    static let cases: [Self] = [
        .init(name: "left", bytes: Data([0x4A, 0x09, 0x0B]), expected: .left),
        .init(name: "right with trailing data", bytes: Data([0x4A, 0x09, 0x0A, 0x00]), expected: .right),
        .init(name: "empty", bytes: Data(), expected: nil),
        .init(name: "truncated", bytes: Data([0x4A, 0x09]), expected: nil),
        .init(name: "wrong vendor", bytes: Data([0x09, 0x4A, 0x0A]), expected: nil),
        .init(name: "Click V1 product", bytes: Data([0x4A, 0x09, 0x09]), expected: nil),
        .init(name: "nonzero data slice offset", bytes: Data([0xFF, 0x4A, 0x09, 0x0B]).dropFirst(), expected: .left)
    ]
}

#if CLICKBRIDGE_STANDALONE_TESTS
@main
private enum ClickSideTests {
    @MainActor
    static func main() async {
        let cases = AdvertisementCase.cases
        let failures = cases.filter { $0.actual != $0.expected }
        for test in failures {
            print("FAIL: \(test.name), expected \(String(describing: test.expected)), got \(String(describing: test.actual))")
        }
        guard failures.isEmpty else { exit(1) }
        print("Passed \(cases.count) advertisement cases")
        for (name, bytes, expected) in ClickNotificationFixtures.cases {
            guard ClickNotificationFixtures.decode(bytes) == expected else {
                print("FAIL: \(name)")
                exit(1)
            }
        }
        print("Passed \(ClickNotificationFixtures.cases.count) notification cases")
        var sessionChecks = 0
        ClickSessionFixtures.run { passed, name in
            guard passed else {
                print("FAIL: \(name)")
                exit(1)
            }
            sessionChecks += 1
        }
        print("Passed \(sessionChecks) session checks")
        var protocolChecks = 0
        do {
            try OpenBikeControlFixtures.run { passed, name in
                guard passed else {
                    print("FAIL: \(name)")
                    exit(1)
                }
                protocolChecks += 1
            }
        } catch {
            print("FAIL: \(error)")
            exit(1)
        }
        print("Passed \(protocolChecks) OpenBikeControl protocol checks")
        do {
            try await ControllerWireFixture.run()
            print("Passed controller wire and power test")
        } catch {
            print("FAIL: controller wire and power test: \(error)")
            exit(1)
        }
    }
}
#else
final class ClickSideTests: XCTestCase {
    func testManufacturerDataIdentifiesOnlyClickV2() {
        for test in AdvertisementCase.cases {
            XCTAssertEqual(test.actual, test.expected, test.name)
        }
    }
}
#endif
