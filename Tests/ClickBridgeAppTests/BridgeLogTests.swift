import Foundation
import XCTest
@testable import ClickBridgeCore
@testable import ClickBridgeApp

final class BridgeLogTests: XCTestCase {
    @MainActor
    func testShiftTimingExport() async {
        let model = BridgeModel()
        for phase in [ClickEvent.Phase.press, .release] {
            let event = ClickEvent(side: .right, button: .rightPlus, phase: phase,
                                   timestamp: .zero, reportStart: .now)
            model.receive(event, elapsed: phase == .press ? .microseconds(1234) : nil)
        }
        XCTAssertEqual(model.lastButton, "Right +")
        XCTAssertTrue(model.logText.contains("Right + press (report to queue 1.234 ms)"))
        XCTAssertEqual(model.log.last?.message, "Right + release")
    }

    @MainActor
    func testRetryLoopPreservesEarlierEvents() async {
        let model = BridgeModel()
        model.receive(.ready, from: .right)
        for _ in 0..<75 {
            model.receive(.error(.discoveryTimedOut), from: .right)
            model.receive(.reconnecting, from: .right)
        }
        XCTAssertEqual(model.sides[.right], .reconnecting)
        XCTAssertEqual(model.log.count, 2)
        XCTAssertEqual(model.log.first?.message, "Right Ready")
        XCTAssertEqual(model.log.last?.repeatCount, 75)
        XCTAssertTrue(model.logText.contains("Right Error (discoveryTimedOut) ×75"))

        model.receive(.error(.discoveryTimedOut), from: .left)
        model.receive(.handshaking, from: .right)
        model.receive(.error(.discoveryTimedOut), from: .right)
        XCTAssertEqual(model.log.filter { $0.message == "Right Error (discoveryTimedOut)" }.map(\.repeatCount), [75, 1])
        XCTAssertEqual(model.log.filter { $0.message == "Left Error (discoveryTimedOut)" }.map(\.repeatCount), [1])
    }
}
