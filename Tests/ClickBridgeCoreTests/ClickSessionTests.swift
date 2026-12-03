import Foundation
#if !CLICKBRIDGE_STANDALONE_TESTS
import XCTest
@testable import ClickBridgeCore
#endif

final class FakeClickClock: ClickClock {
    private struct Timer {
        let deadline: Duration
        let action: () -> Void
    }

    var now: Duration = .zero
    private var timers: [UUID: Timer] = [:]

    func schedule(after delay: Duration, _ action: @escaping () -> Void) -> () -> Void {
        let id = UUID()
        timers[id] = Timer(deadline: now + delay, action: action)
        return { [weak self] in self?.timers.removeValue(forKey: id) }
    }

    func advance(by delta: Duration) {
        let target = now + delta
        while let (id, timer) = timers.min(by: { $0.value.deadline < $1.value.deadline }),
              timer.deadline <= target {
            now = timer.deadline
            timers.removeValue(forKey: id)
            timer.action()
        }
        now = target
    }
}

final class SessionFixture {
    let clock = FakeClickClock()
    var writes: [Data] = []
    var events: [ClickEvent] = []
    var states: [ClickConnectionState] = []
    let side: ClickSide
    let leftMode: ClickLeftMode
    var onEvent: (ClickEvent) -> Void = { _ in }

    lazy var session = ClickSession(side: side, leftMode: leftMode, clock: clock,
                                   write: { [weak self] in self?.writes.append($0) },
                                   onState: { [weak self] in self?.states.append($0) },
                                   onEvent: { [weak self] event in
        self?.events.append(event)
        self?.onEvent(event)
    })

    init(side: ClickSide = .right, leftMode: ClickLeftMode = .standard) {
        self.side = side
        self.leftMode = leftMode
    }

    func handshake() {
        session.connected()
        session.subscribed(.async)
        session.subscribed(.sync)
        session.receivedSync(Data("RideOn".utf8) + Data([2, 3]))
    }

    func buttons(_ pressed: ClickButton...) {
        var bitmap = ~pressed.reduce(UInt32(0)) { $0 | $1.rawValue }
        var packet = Data([0x23, 8])
        while bitmap >= 128 {
            packet.append(UInt8(bitmap & 0x7F) | 0x80)
            bitmap >>= 7
        }
        packet.append(UInt8(bitmap))
        session.receivedAsync(packet)
    }
}

enum ClickSessionFixtures {
    static func run(check: (Bool, String) -> Void) {
        let retry = SessionFixture()
        retry.session.discovered()
        retry.session.connecting(retry: false)
        retry.session.connected()
        retry.session.subscribed(.async)
        retry.session.subscribed(.async)
        retry.session.receivedSync(Data("RideOn".utf8))
        check(retry.writes.isEmpty && retry.session.state == .handshaking, "wait for both unique subscriptions")
        retry.session.subscribed(.sync)
        check(retry.writes == [Data("RideOn".utf8)], "send RideOn once after subscriptions")
        retry.clock.advance(by: .seconds(10))
        check(retry.writes.count == 3 && retry.session.state == .handshaking, "retry after 5 and 10 seconds")
        retry.clock.advance(by: .seconds(5))
        check(retry.writes.count == 3 && retry.session.state == .error(.handshakeTimedOut), "bound retries")
        check(retry.states == [.discovered, .connecting, .handshaking, .error(.handshakeTimedOut)], "report lifecycle states")

        let right = SessionFixture()
        right.handshake()
        right.session.receivedAsync(Data([0x23, 8, 0xFF]))
        check(right.session.state == .awaitingInput, "malformed input does not establish readiness")
        right.buttons(.rightPlus)
        right.buttons(.rightPlus, .leftMinus)
        right.buttons()
        check(right.events.isEmpty && right.session.state == .ready, "held baseline and opposite-side buttons are suppressed")
        right.clock.advance(by: .milliseconds(20))
        right.buttons(.rightPlus, .b)
        right.buttons(.rightPlus, .b)
        right.session.receivedAsync(Data([0x23, 8, 0xFF]))
        check(right.events.map(\.button) == [.b, .rightPlus] && right.events.allSatisfy {
            $0.side == .right && $0.phase == .press && $0.timestamp == .milliseconds(20)
        }, "emit simultaneous presses once with monotonic time")
        right.buttons(.b)
        right.session.disconnected()
        right.session.disconnected()
        right.clock.advance(by: .seconds(20))
        check(right.events.suffix(2).map(\.button) == [.rightPlus, .b] &&
              right.events.suffix(2).allSatisfy { $0.phase == .release } &&
              right.writes.count == 1, "emit releases and cancel retries on teardown")

        let left = SessionFixture(side: .left)
        left.handshake()
        left.buttons()
        left.buttons(.rightPlus, .b, .leftMinus)
        check(left.events.map(\.button) == [.leftMinus] && left.events.first?.side == .left, "filter relayed right buttons")
        left.session.receivedAsync(Data([0xFE]))
        check(left.session.state == .error(.lostControl) && left.events.last?.phase == .release, "clear input on lost control")
        left.session.connecting(retry: true)
        left.handshake()
        left.buttons(.leftMinus)
        check(left.events.count == 2, "reconnect does not replay a held press")

        let restarting = SessionFixture(side: .left, leftMode: .scheduledRestart)
        let independent = SessionFixture(leftMode: .scheduledRestart)
        restarting.handshake()
        independent.handshake()
        restarting.buttons()
        restarting.buttons(.leftMinus)
        independent.buttons()
        restarting.clock.advance(by: .seconds(49))
        check(restarting.writes.count == 1, "wait 50 seconds from handshake before requesting reset")
        restarting.clock.advance(by: .seconds(1))
        check(restarting.writes.last == Data([0x18]) && restarting.session.state == .restarting,
              "write left reset and wait for peripheral disconnect")
        check(restarting.events.last?.phase == .release, "clear held button on restart")
        restarting.buttons(.leftMinus)
        check(restarting.events.count == 2, "ignore input during restart")
        independent.clock.advance(by: .seconds(55))
        independent.buttons(.rightPlus)
        check(independent.session.state == .ready && independent.writes.count == 1 &&
              independent.events.map(\.button) == [.rightPlus], "right session stays active during left restart")

        restarting.session.disconnected()
        restarting.session.connecting(retry: true)
        restarting.handshake()
        restarting.buttons(.leftMinus)
        restarting.clock.advance(by: .seconds(5))
        check(restarting.session.state == .ready && restarting.events.count == 2,
              "cancel reboot watchdog on disconnect and suppress held baseline on reconnect")
        restarting.clock.advance(by: .seconds(45))
        check(restarting.writes.filter { $0 == Data([0x18]) }.count == 2,
              "schedule the next restart from the new handshake")
        restarting.clock.advance(by: .seconds(5))
        check(restarting.session.state == .error(.restartTimedOut), "report a reset without a subsequent disconnect")

        let cancelled = SessionFixture(side: .left, leftMode: .scheduledRestart)
        cancelled.handshake()
        cancelled.clock.advance(by: .seconds(49))
        cancelled.session.disconnected()
        cancelled.clock.advance(by: .seconds(90))
        check(cancelled.session.state == .disconnected && cancelled.writes.count == 1,
              "cancel a scheduled reset on disconnect or shutdown")

        let manual = SessionFixture(side: .left, leftMode: .manualActivation)
        manual.handshake()
        manual.session.receivedSync(Data("RideOn".utf8))
        manual.clock.advance(by: .seconds(55))
        check(manual.writes == [Data("RideOn".utf8), Data([0xFF, 0x04, 0x00])] &&
              manual.session.state == .awaitingInput, "activate left once per handshake without a restart timer")
        let manualRight = SessionFixture(leftMode: .manualActivation)
        manualRight.handshake()
        check(manualRight.writes == [Data("RideOn".utf8)], "never send manual activation to the right")

        let encrypted = SessionFixture()
        encrypted.session.connected()
        encrypted.session.subscribed(.async)
        encrypted.session.subscribed(.sync)
        encrypted.session.receivedSync(Data("RideOn".utf8) + Data([2, 3, 4]))
        encrypted.clock.advance(by: .seconds(20))
        check(encrypted.session.state == .error(.encryptedHandshake) && encrypted.writes.count == 1,
              "surface encrypted responses and cancel retries")
    }
}

#if !CLICKBRIDGE_STANDALONE_TESTS
final class ClickSessionTests: XCTestCase {
    func testHandshakeAndEvents() {
        ClickSessionFixtures.run { XCTAssertTrue($0, $1) }
    }
}
#endif
