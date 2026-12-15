import AppKit
import Foundation
import Network
#if !CLICKBRIDGE_STANDALONE_TESTS
import XCTest
@testable import ClickBridgeCore
#endif

/// Runs the production router and TCP listener with raw BLE reports from a fake link.
final class ControllerWireFixture {
    enum Failure: Error {
        case timedOut
        case unexpectedStatus(Data?)
        case unexpectedShifts(Data?)
        case unexpectedPowerState
        case unexpectedTiming
    }

    private var timings: [Duration] = []
    private let right = SessionFixture(side: .right)
    private let left = SessionFixture(side: .left, leftMode: .scheduledRestart)
    private let notifications = NotificationCenter()
    private var powerObserver: ClickBluetoothPowerObserver?
    private var server: OpenBikeControlServer?
    private var client: NWConnection?
    private var continuation: CheckedContinuation<Void, Error>?
    private var timeout: DispatchWorkItem?

    @MainActor
    static func run() async throws {
        let fixture = ControllerWireFixture()
        try await withCheckedThrowingContinuation { fixture.start($0) }
    }

    private func start(_ continuation: CheckedContinuation<Void, Error>) {
        self.continuation = continuation
        let server = OpenBikeControlServer(id: UUID()) { [weak self] event in
            if case let .listening(port) = event { self?.connect(to: port) }
        }
        self.server = server
        for controller in [right, left] {
            controller.onEvent = { [weak self, weak server] event in
                server?.routeShift(event) { self?.timings.append($0) }
            }
        }
        let powerObserver = ClickBluetoothPowerObserver(center: notifications, connect: { [weak self] in
            guard let self else { return }
            for controller in [self.right, self.left] {
                controller.handshake()
                controller.buttons()
            }
        }, disconnect: { [weak self] in
            self?.right.session.disconnected()
            self?.left.session.disconnected()
        })
        self.powerObserver = powerObserver
        powerObserver.start()

        // A release of this press must not be sent to a client that connects later.
        right.buttons(.b)

        let timeout = DispatchWorkItem { [weak self] in self?.finish(.failure(Failure.timedOut)) }
        self.timeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: timeout)
        do {
            try server.start(advertise: false)
        } catch {
            finish(.failure(error))
        }
    }

    private func connect(to port: UInt16) {
        guard let port = NWEndpoint.Port(rawValue: port) else {
            finish(.failure(Failure.timedOut))
            return
        }
        let client = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
        self.client = client
        client.start(queue: .main)
        client.receive(minimumIncompleteLength: 3, maximumLength: 3) { [weak self] data, _, _, error in
            guard let self else { return }
            if let error {
                self.finish(.failure(error))
            } else if data == Data([2, 0xFF, 1]) {
                self.sendReports()
            } else {
                self.finish(.failure(Failure.unexpectedStatus(data)))
            }
        }
    }

    private func sendReports() {
        right.buttons()
        left.buttons(.rightPlus, .b)
        left.buttons()
        right.buttons(.a)
        right.buttons(.rightPlus)
        right.buttons(.rightPlus)
        right.buttons()
        right.buttons(.b)
        right.session.disconnected()
        right.handshake()
        right.buttons(.b)
        right.buttons()
        right.buttons(.rightPlus)
        right.buttons()

        right.buttons(.b)
        left.buttons(.leftMinus)
        left.clock.advance(by: .seconds(50))
        right.buttons(.rightPlus, .b)
        right.buttons(.b)
        right.buttons()
        left.session.disconnected()
        left.handshake()
        left.buttons(.leftMinus)
        left.buttons()
        left.buttons(.leftMinus)
        left.buttons()

        notifications.post(name: NSWorkspace.willSleepNotification, object: nil)
        left.clock.advance(by: .seconds(75))
        guard left.writes.filter({ $0 == Data([0x18]) }).count == 1, left.session.state == .disconnected else {
            finish(.failure(Failure.unexpectedPowerState))
            return
        }
        notifications.post(name: NSWorkspace.didWakeNotification, object: nil)
        left.clock.advance(by: .seconds(49))
        guard left.writes.filter({ $0 == Data([0x18]) }).count == 1, left.session.state == .ready else {
            finish(.failure(Failure.unexpectedPowerState))
            return
        }
        right.buttons(.rightPlus)
        right.buttons()

        // Seven press frames, excluding offline, unassigned, duplicate and overlapping presses.
        guard timings.count == 7, timings.allSatisfy({ $0 >= .zero }) else {
            finish(.failure(Failure.unexpectedTiming))
            return
        }
        let expected = Data([
            1, 1, 1, 1, 1, 0, // A right + press/release, with its duplicate suppressed.
            1, 2, 1, 1, 2, 0, // Right B, released when Bluetooth disconnects.
            1, 1, 1, 1, 1, 0, // A new right + press after reconnecting with B held.
            1, 2, 1,           // Right B held through an overlapping left − and left restart.
            1, 1, 1, 1, 1, 0, // Right + during the left restart.
            1, 2, 0,           // The final physical release ends Shift Down.
            1, 2, 1, 1, 2, 0, // Left − works on a fresh press after re-handshake.
            1, 1, 1, 1, 1, 0  // Shifts still reach the same peer after simulated sleep and wake.
        ])
        client?.receive(minimumIncompleteLength: expected.count, maximumLength: expected.count + 3) {
            [weak self] data, _, _, error in
            guard let self else { return }
            if let error {
                self.finish(.failure(error))
            } else if data == expected {
                self.finish(.success(()))
            } else {
                self.finish(.failure(Failure.unexpectedShifts(data)))
            }
        }
    }

    private func finish(_ result: Result<Void, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        timeout?.cancel()
        client?.cancel()
        powerObserver?.stop()
        server?.stop()
        continuation.resume(with: result)
    }
}

#if !CLICKBRIDGE_STANDALONE_TESTS
final class ControllerShiftingTests: XCTestCase {
    @MainActor
    func testControllerShiftsOverTCP() async throws {
        try await ControllerWireFixture.run()
    }
}
#endif
