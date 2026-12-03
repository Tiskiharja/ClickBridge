import AppKit
import Foundation

/// Stops controller sessions on system sleep and reconnects them on wake.
public final class ClickBluetoothPowerObserver {
    private let center: NotificationCenter
    private let connect: () -> Void
    private let disconnect: () -> Void
    private var observers: [NSObjectProtocol] = []
    private var asleep = false

    public convenience init(bluetooth: ClickBluetooth) {
        self.init(center: NSWorkspace.shared.notificationCenter, connect: bluetooth.start, disconnect: bluetooth.stop)
    }

    init(center: NotificationCenter, connect: @escaping () -> Void, disconnect: @escaping () -> Void) {
        self.center = center
        self.connect = connect
        self.disconnect = disconnect
    }

    deinit {
        observers.forEach(center.removeObserver)
    }

    public func start() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard observers.isEmpty else { return }
        observers = [
            center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                guard let self, !self.asleep else { return }
                self.asleep = true
                self.disconnect()
            },
            center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                guard let self, self.asleep else { return }
                self.asleep = false
                self.connect()
            }
        ]
        connect()
    }

    public func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !observers.isEmpty else { return }
        observers.forEach(center.removeObserver)
        observers.removeAll()
        asleep = false
        disconnect()
    }
}
