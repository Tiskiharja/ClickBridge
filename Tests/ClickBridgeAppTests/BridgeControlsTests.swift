import AppKit
import XCTest
@testable import ClickBridgeApp
@testable import ClickBridgeCore

private final class FakeServer: BridgeServer {
    var emit: ((OpenBikeControlServer.Event) -> Void)?
    var started = false
    var accepting = false
    var edges: [String] = []

    func start(advertise: Bool) throws { started = true }
    func stop() { started = false }

    func button(_ shift: OpenBikeControlShift, pressed: Bool) -> Int {
        guard accepting else { return 0 }
        edges.append("\(shift) \(pressed)")
        return 1
    }

    func routeShift(_ event: ClickEvent, onQueuedPress: (Duration) -> Void) -> Int? { nil }
}

@MainActor
final class BridgeControlsTests: XCTestCase {
    private let suite = "ClickBridgeTests.\(UUID())"
    private let server = FakeServer()
    private let notifications = NotificationCenter()
    private var starts = 0
    private var stops = 0

    private func makeModel() -> BridgeModel {
        BridgeModel(defaults: UserDefaults(suiteName: suite)!, makeServer: { [server] _, emit in
            server.emit = emit
            return server
        }, makeObserver: { [unowned self] _ in
            ClickBluetoothPowerObserver(center: notifications, connect: { self.starts += 1 },
                                        disconnect: { self.stops += 1 })
        })
    }

    func testModeCountdownAndControllerControls() async throws {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let model = makeModel()
        XCTAssertEqual(model.mode, .rightOnly)
        model.mode = .leftRestart
        XCTAssertEqual(makeModel().mode, .leftRestart)
        model.start()
        model.start()
        XCTAssertEqual(starts, 1)
        server.emit?(.clients(1))
        let before = ContinuousClock.now
        model.receive(.awaitingInput, from: .left)
        let deadline = try XCTUnwrap(model.restartDeadline)
        XCTAssertGreaterThanOrEqual(deadline, before.advanced(by: ClickLeftMode.restartInterval))
        XCTAssertLessThanOrEqual(deadline, ContinuousClock.now.advanced(by: ClickLeftMode.restartInterval))
        model.receive(.ready, from: .left)
        model.receive(.disconnected, from: .right)
        XCTAssertEqual(model.restartDeadline, deadline)
        model.receive(.restarting, from: .left)
        XCTAssertNil(model.restartDeadline)
        XCTAssertNotNil(model.lastRestart)
        model.receive(.awaitingInput, from: .left)
        model.disconnectControllers()
        XCTAssertFalse(model.controllersEnabled)
        XCTAssertNil(model.restartDeadline)
        XCTAssertNil(model.lastRestart)
        XCTAssertTrue(model.sides.isEmpty)
        model.connectControllers()
        model.resetControllers()
        XCTAssertEqual(starts, 3)
        XCTAssertEqual(stops, 2)
        XCTAssertEqual(model.clientCount, 1)
        XCTAssertTrue(server.started)
        model.stop()
        model.stop()
        XCTAssertEqual(stops, 3)
        XCTAssertFalse(server.started)
        XCTAssertFalse(model.running)
        XCTAssertEqual(model.clientCount, 0)
    }

    func testRepeatedSleepAndWakeAfterResetAndStop() async {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let model = makeModel()
        model.start()
        model.resetControllers()
        server.emit?(.clients(1))
        for _ in 0..<2 { notifications.post(name: NSWorkspace.willSleepNotification, object: nil) }
        XCTAssertEqual(stops, 2)
        XCTAssertTrue(server.started)
        for _ in 0..<2 { notifications.post(name: NSWorkspace.didWakeNotification, object: nil) }
        XCTAssertEqual(starts, 3)
        XCTAssertEqual(model.clientCount, 1)
        model.stop()
        notifications.post(name: NSWorkspace.willSleepNotification, object: nil)
        notifications.post(name: NSWorkspace.didWakeNotification, object: nil)
        XCTAssertEqual(starts, 3)
        XCTAssertEqual(stops, 3)
    }

    func testShiftControlsAndClientRecovery() async throws {
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let model = makeModel()
        model.start()
        server.emit?(.clients(0))
        model.testShift(.down)
        XCTAssertFalse(model.testingShift)
        server.accepting = true
        server.emit?(.clients(1))
        XCTAssertEqual(model.networkStatus, "Client connected")
        XCTAssertTrue(server.edges.isEmpty)
        model.testShift(.up)
        model.testShift(.down)
        XCTAssertTrue(model.testingShift)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(server.edges, ["up true", "up false"])
        XCTAssertFalse(model.testingShift)
        server.emit?(.clients(0))
        XCTAssertEqual(model.networkStatus, "Waiting for MyWhoosh")
        XCTAssertTrue(model.controllersEnabled)
        server.emit?(.clients(1))
        model.testShift(.down)
        model.stop()
        model.start()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(server.edges, ["up true", "up false", "down true"])
        XCTAssertFalse(model.testingShift)
        server.emit?(.failed)
        XCTAssertEqual(model.networkStatus, "Listener failed")
        XCTAssertFalse(model.running)
        XCTAssertFalse(model.controllersEnabled)
    }
}
