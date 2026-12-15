import Foundation

public enum ClickLeftMode: Sendable {
    case standard
    case scheduledRestart
    case manualActivation

    public static let restartInterval: Duration = .seconds(50)
}

public enum ClickConnectionState: Equatable, Sendable {
    case disconnected
    case discovered
    case connecting
    case handshaking
    case awaitingInput
    case ready
    case restarting
    case reconnecting
    case error(ClickConnectionError)
}

public enum ClickConnectionError: String, Error, Sendable {
    case connectionFailed
    case discoveryTimedOut
    case missingService
    case missingCharacteristics
    case subscriptionFailed
    case writeFailed
    case handshakeTimedOut
    case restartTimedOut
    case encryptedHandshake
    case lostControl
}

public struct ClickEvent: Equatable, Sendable {
    public enum Phase: String, Sendable { case press, release }

    public let side: ClickSide
    public let button: ClickButton
    public let phase: Phase
    /// Elapsed monotonic time since the bridge clock was created.
    public let timestamp: Duration
    /// Start of report processing. Disconnect cleanup has no incoming report.
    let reportStart: ContinuousClock.Instant?
}

protocol ClickClock {
    var now: Duration { get }
    func schedule(after delay: Duration, _ action: @escaping () -> Void) -> () -> Void
}

final class ClickSession {
    enum Subscription: Hashable { case async, sync }

    private static let rideOn = Data("RideOn".utf8)
    private static let reset = Data([0x18])
    private static let activate = Data([0xFF, 0x04, 0x00])
    private let side: ClickSide
    private let leftMode: ClickLeftMode
    private let clock: ClickClock
    private let write: (Data) -> Void
    private let onState: (ClickConnectionState) -> Void
    private let onEvent: (ClickEvent) -> Void
    private var subscriptions: Set<Subscription> = []
    private var cancelTimer: (() -> Void)?
    private var attempts = 0
    private var observed: Set<ClickButton>?
    private var reported: Set<ClickButton> = []

    private(set) var state: ClickConnectionState = .disconnected {
        didSet {
            if state != oldValue { onState(state) }
        }
    }

    init(side: ClickSide, leftMode: ClickLeftMode = .standard, clock: ClickClock,
         write: @escaping (Data) -> Void,
         onState: @escaping (ClickConnectionState) -> Void, onEvent: @escaping (ClickEvent) -> Void) {
        self.side = side
        self.leftMode = leftMode
        self.clock = clock
        self.write = write
        self.onState = onState
        self.onEvent = onEvent
    }

    deinit { cancelTimer?() }

    func discovered() { state = .discovered }

    func connecting(retry: Bool) { state = retry ? .reconnecting : .connecting }

    func connected() { state = .handshaking }

    func subscribed(_ stream: Subscription) {
        guard state == .handshaking, subscriptions.insert(stream).inserted,
              subscriptions.count == 2 else { return }
        sendRideOn()
    }

    func receivedSync(_ data: Data) {
        guard state == .handshaking, attempts > 0, data.starts(with: Self.rideOn) else { return }
        if data.count > 8 {
            fail(.encryptedHandshake)
            return
        }
        cancelTimer?()
        cancelTimer = nil
        state = .awaitingInput
        guard side == .left, state == .awaitingInput else { return }
        switch leftMode {
        case .standard:
            break
        case .scheduledRestart:
            cancelTimer = clock.schedule(after: ClickLeftMode.restartInterval) { [weak self] in self?.restart() }
        case .manualActivation:
            write(Self.activate)
        }
    }

    func receivedAsync(_ data: Data) {
        guard state == .awaitingInput || state == .ready else { return }
        if data.first == 0xFE {
            fail(.lostControl)
            return
        }
        let reportStart = ContinuousClock.now
        guard let notification = ClickNotification(data) else { return }
        let current = notification.pressed.filter { $0.side == side }
        guard let previous = observed else {
            observed = current
            state = .ready
            return
        }

        let releases = reported.subtracting(current)
        let presses = current.subtracting(previous)
        observed = current
        reported.subtract(releases)
        reported.formUnion(presses)
        emit(releases, phase: .release, reportStart: reportStart)
        emit(presses, phase: .press, reportStart: reportStart)
    }

    func fail(_ error: ClickConnectionError) {
        clearConnection()
        state = .error(error)
    }

    func disconnected() {
        clearConnection()
        state = .disconnected
    }

    private func restart() {
        guard state == .awaitingInput || state == .ready else { return }
        state = .restarting
        clearConnection()
        guard state == .restarting else { return }

        cancelTimer = clock.schedule(after: .seconds(5)) { [weak self] in
            guard let self, self.state == .restarting else { return }
            self.fail(.restartTimedOut)
        }
        write(Self.reset)
    }

    private func sendRideOn() {
        attempts += 1
        cancelTimer = clock.schedule(after: .seconds(5)) { [weak self] in
            guard let self, self.state == .handshaking else { return }
            if self.attempts < 3 {
                self.sendRideOn()
            } else {
                self.fail(.handshakeTimedOut)
            }
        }
        write(Self.rideOn)
    }

    private func clearConnection() {
        cancelTimer?()
        cancelTimer = nil
        attempts = 0
        subscriptions.removeAll()
        observed = nil
        let releases = reported
        reported.removeAll()
        emit(releases, phase: .release)
    }

    private func emit(_ buttons: Set<ClickButton>, phase: ClickEvent.Phase, reportStart: ContinuousClock.Instant? = nil) {
        guard !buttons.isEmpty else { return }
        let timestamp = clock.now
        for button in ClickButton.allCases where buttons.contains(button) {
            onEvent(ClickEvent(side: side, button: button, phase: phase, timestamp: timestamp,
                               reportStart: reportStart))
        }
    }
}
