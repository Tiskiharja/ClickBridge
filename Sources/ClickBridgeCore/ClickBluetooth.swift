import CoreBluetooth
import Foundation

private enum ClickUUID {
    static let service = CBUUID(string: "00000001-19CA-4651-86E5-FA29DCDD09D1")
    static let serviceFC82 = CBUUID(string: "FC82")
    static let async = CBUUID(string: "00000002-19CA-4651-86E5-FA29DCDD09D1")
    static let rx = CBUUID(string: "00000003-19CA-4651-86E5-FA29DCDD09D1")
    static let tx = CBUUID(string: "00000004-19CA-4651-86E5-FA29DCDD09D1")
}

private final class MainQueueClickClock: ClickClock {
    private let origin = ContinuousClock.now

    var now: Duration { origin.duration(to: .now) }

    func schedule(after delay: Duration, _ action: @escaping () -> Void) -> () -> Void {
        let item = DispatchWorkItem(block: action)
        let components = delay.components
        let seconds = Double(components.seconds) + Double(components.attoseconds) / 1e18
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
        return { item.cancel() }
    }
}

/// Click V2 scanning and independent connections. Create, start and stop on the main queue.
public final class ClickBluetooth: NSObject, CBCentralManagerDelegate {
    public enum Availability: String, Sendable {
        case unknown, resetting, unsupported, unauthorized, poweredOff, poweredOn
    }

    private let clock = MainQueueClickClock()
    private let sides: Set<ClickSide>
    private let leftMode: ClickLeftMode
    private let onAvailability: (Availability) -> Void
    private let onState: (ClickSide, ClickConnectionState) -> Void
    private let onEvent: (ClickEvent) -> Void

    private var central: CBCentralManager?
    private var links: [ClickSide: ClickLink] = [:]

    public init(sides: Set<ClickSide> = Set(ClickSide.allCases), leftMode: ClickLeftMode = .standard,
                onAvailability: @escaping (Availability) -> Void,
                onState: @escaping (ClickSide, ClickConnectionState) -> Void,
                onEvent: @escaping (ClickEvent) -> Void) {
        self.sides = sides
        self.leftMode = leftMode
        self.onAvailability = onAvailability
        self.onState = onState
        self.onEvent = onEvent
    }

    public func start() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard central == nil else { return }
        central = CBCentralManager(delegate: self, queue: .main)
    }

    public func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard let manager = central else { return }
        central = nil
        manager.delegate = nil
        manager.stopScan()
        discardLinks(using: manager)
    }

    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central === self.central else { return }
        let availability: Availability
        switch central.state {
        case .unknown: availability = .unknown
        case .resetting: availability = .resetting
        case .unsupported: availability = .unsupported
        case .unauthorized: availability = .unauthorized
        case .poweredOff: availability = .poweredOff
        case .poweredOn: availability = .poweredOn
        @unknown default: availability = .unknown
        }
        onAvailability(availability)
        guard central === self.central else { return }
        if availability == .poweredOn {
            central.scanForPeripherals(withServices: [ClickUUID.service, ClickUUID.serviceFC82])
        } else {
            discardLinks(using: central)
        }
    }

    public func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                               advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard central === self.central,
              let data = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
              let side = ClickSide(manufacturerData: data), sides.contains(side), links[side] == nil,
              link(for: peripheral) == nil else { return }

        let link = ClickLink(side: side, peripheral: peripheral, leftMode: leftMode, clock: clock, onState: { [weak self] state in
            let active = self?.links[side]
            self?.onState(side, state)
            if case .error = state, let self, let active, self.links[side] === active,
               active.peripheral.state != .disconnected {
                self.central?.cancelPeripheralConnection(active.peripheral)
            }
        }, onEvent: onEvent)
        links[side] = link
        link.session.discovered()
        connect(link, using: central, retry: false)
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard central === self.central, let link = link(for: peripheral) else { return }
        switch link.session.state {
        case .connecting, .reconnecting:
            link.beginDiscovery()
        default:
            central.cancelPeripheralConnection(peripheral)
        }
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard central === self.central, let link = link(for: peripheral) else { return }
        switch link.session.state {
        case .connecting, .reconnecting:
            link.session.fail(.connectionFailed)
        default:
            break
        }
        connectionEnded(link, using: central)
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard central === self.central, let link = link(for: peripheral) else { return }
        connectionEnded(link, using: central)
    }

    private func link(for peripheral: CBPeripheral) -> ClickLink? {
        links.values.first { $0.peripheral === peripheral }
    }

    private func connect(_ link: ClickLink, using central: CBCentralManager, retry: Bool) {
        guard links[link.side] === link, central.state == .poweredOn else { return }
        link.session.connecting(retry: retry)
        guard links[link.side] === link else { return }
        link.armDiscoveryTimeout()
        central.connect(link.peripheral)
    }

    private func connectionEnded(_ link: ClickLink, using central: CBCentralManager) {
        guard links[link.side] === link else { return }
        link.clearDiscovery()
        switch link.session.state {
        case .error(.encryptedHandshake), .error(.lostControl):
            return
        case .error:
            break
        default:
            link.session.disconnected()
        }
        guard links[link.side] === link, central.state == .poweredOn else { return }
        let delay = link.retryDelay
        link.retryDelay = min(delay * 2, 8)
        link.session.connecting(retry: true)
        guard links[link.side] === link else { return }
        link.cancelReconnect?()
        link.cancelReconnect = clock.schedule(after: .seconds(delay)) { [weak self, weak central, weak link] in
            guard let self, let central, let link else { return }
            link.cancelReconnect = nil
            self.connect(link, using: central, retry: true)
        }
    }

    private func discardLinks(using central: CBCentralManager) {
        let existing = links
        links.removeAll()
        for link in existing.values {
            link.cancelReconnect?()
            link.clearDiscovery()
            link.session.disconnected()
            central.cancelPeripheralConnection(link.peripheral)
        }
    }
}

private final class ClickLink: NSObject, CBPeripheralDelegate {
    let side: ClickSide
    let peripheral: CBPeripheral
    private let leftMode: ClickLeftMode
    private let clock: ClickClock
    private let onState: (ClickConnectionState) -> Void
    private let onEvent: (ClickEvent) -> Void

    private var pendingServices: Set<ObjectIdentifier> = []
    private var async: CBCharacteristic?
    private var rx: CBCharacteristic?
    private var tx: CBCharacteristic?
    private var cancelDiscoveryTimeout: (() -> Void)?
    var cancelReconnect: (() -> Void)?
    var retryDelay = 1

    lazy var session = ClickSession(side: side, leftMode: leftMode, clock: clock,
                                   write: { [weak self] in self?.write($0) },
                                   onState: { [weak self] state in
        if state == .ready { self?.retryDelay = 1 }
        self?.onState(state)
    }, onEvent: onEvent)

    init(side: ClickSide, peripheral: CBPeripheral, leftMode: ClickLeftMode, clock: ClickClock,
         onState: @escaping (ClickConnectionState) -> Void, onEvent: @escaping (ClickEvent) -> Void) {
        self.side = side
        self.peripheral = peripheral
        self.leftMode = leftMode
        self.clock = clock
        self.onState = onState
        self.onEvent = onEvent
    }

    deinit {
        cancelDiscoveryTimeout?()
        cancelReconnect?()
    }

    func armDiscoveryTimeout() {
        cancelDiscoveryTimeout?()
        cancelDiscoveryTimeout = clock.schedule(after: .seconds(20)) { [weak self] in
            self?.session.fail(.discoveryTimedOut)
        }
    }

    func beginDiscovery() {
        peripheral.delegate = self
        session.connected()
        guard peripheral.delegate === self else { return }
        peripheral.discoverServices(nil)
    }

    func clearDiscovery() {
        peripheral.delegate = nil
        cancelDiscoveryTimeout?()
        cancelDiscoveryTimeout = nil
        pendingServices.removeAll()
        async = nil
        rx = nil
        tx = nil
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard session.state == .handshaking else { return }
        guard error == nil, let services = peripheral.services, !services.isEmpty else {
            session.fail(.missingService)
            return
        }
        pendingServices = Set(services.map(ObjectIdentifier.init))
        for service in services {
            peripheral.discoverCharacteristics([ClickUUID.async, ClickUUID.rx, ClickUUID.tx], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard session.state == .handshaking,
              pendingServices.remove(ObjectIdentifier(service)) != nil else { return }
        if error == nil {
            for characteristic in service.characteristics ?? [] {
                switch characteristic.uuid {
                case ClickUUID.async: async = characteristic
                case ClickUUID.rx: rx = characteristic
                case ClickUUID.tx: tx = characteristic
                default: break
                }
            }
        }
        guard pendingServices.isEmpty else { return }
        guard let async, let rx, let tx,
              !(rx.properties.intersection([.write, .writeWithoutResponse])).isEmpty else {
            session.fail(.missingCharacteristics)
            return
        }
        peripheral.setNotifyValue(true, for: async)
        peripheral.setNotifyValue(true, for: tx)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic,
                    error: Error?) {
        let subscription: ClickSession.Subscription
        if characteristic === async {
            subscription = .async
        } else if characteristic === tx {
            subscription = .sync
        } else {
            return
        }

        guard error == nil, characteristic.isNotifying else {
            session.fail(.subscriptionFailed)
            return
        }
        session.subscribed(subscription)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let value = characteristic.value else { return }
        if characteristic === async {
            session.receivedAsync(value)
        } else if characteristic === tx {
            session.receivedSync(value)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if characteristic === rx, error != nil { session.fail(.writeFailed) }
    }

    private func write(_ data: Data) {
        guard let rx else { return }
        if cancelDiscoveryTimeout != nil, let tx, tx.properties.contains(.read) {
            peripheral.readValue(for: tx)
        }
        cancelDiscoveryTimeout?()
        cancelDiscoveryTimeout = nil
        let type: CBCharacteristicWriteType = rx.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        peripheral.writeValue(data, for: rx, type: type)
    }
}
