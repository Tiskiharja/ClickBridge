import ClickBridgeCore
import Combine
import Foundation

enum BridgeMode: String, CaseIterable, Identifiable {
    case rightOnly
    case leftRestart
    case leftManual

    var id: Self { self }

    var title: String {
        switch self {
        case .rightOnly: "Right only"
        case .leftRestart: "Both with left restart"
        case .leftManual: "Both with prior activation"
        }
    }

    var leftMode: ClickLeftMode? {
        switch self {
        case .rightOnly: nil
        case .leftRestart: .scheduledRestart
        case .leftManual: .manualActivation
        }
    }
}

struct BridgeLogEntry: Identifiable {
    let id = UUID()
    let time = Date()
    let message: String
    private(set) var repeatCount = 1
    private var lastOccurrence: Date?

    init(message: String) { self.message = message }

    var text: String {
        guard let lastOccurrence else { return message }
        return "\(message) ×\(repeatCount) (last at \(lastOccurrence.formatted(.iso8601)))"
    }

    mutating func recordRepeat() {
        repeatCount += 1
        lastOccurrence = Date()
    }
}

protocol BridgeServer: AnyObject {
    func start(advertise: Bool) throws
    func stop()
    @discardableResult func button(_ shift: OpenBikeControlShift, pressed: Bool) -> Int
    @discardableResult func routeShift(_ event: ClickEvent, onQueuedPress: (Duration) -> Void) -> Int?
}

extension OpenBikeControlServer: BridgeServer {}

@MainActor
final class BridgeModel: ObservableObject {
    @Published var mode: BridgeMode {
        didSet { defaults.set(mode.rawValue, forKey: "bridgeMode") }
    }

    @Published private(set) var running = false
    @Published private(set) var controllersEnabled = false
    @Published private(set) var availability: ClickBluetooth.Availability = .unknown
    @Published private(set) var sides: [ClickSide: ClickConnectionState] = [:]
    @Published private(set) var clientCount = 0
    @Published private(set) var networkStatus = "Stopped"
    @Published private(set) var lastButton: String?
    @Published private(set) var lastRestart: Date?
    @Published private(set) var restartDeadline: ContinuousClock.Instant?
    @Published private(set) var log: [BridgeLogEntry] = []
    @Published private(set) var testingShift = false
    @Published var exportingLog = false

    private let defaults: UserDefaults
    typealias ServerFactory = (UUID, @escaping (OpenBikeControlServer.Event) -> Void) -> BridgeServer
    private let makeServer: ServerFactory
    private let makeObserver: (ClickBluetooth) -> ClickBluetoothPowerObserver
    private var server: BridgeServer?
    private var bluetoothPower: ClickBluetoothPowerObserver?
    private var release: DispatchWorkItem?
    private var discoveryTimeoutEntries: [ClickSide: UUID] = [:]

    init(defaults: UserDefaults = .standard,
         makeServer: @escaping ServerFactory = { OpenBikeControlServer(id: $0, onEvent: $1) },
         makeObserver: @escaping (ClickBluetooth) -> ClickBluetoothPowerObserver = ClickBluetoothPowerObserver.init(bluetooth:)) {
        self.makeServer = makeServer
        self.makeObserver = makeObserver
        self.defaults = defaults
        mode = defaults.string(forKey: "bridgeMode").flatMap(BridgeMode.init(rawValue:)) ?? .rightOnly
    }

    var logText: String {
        log.map { "\($0.time.formatted(.iso8601)) \($0.text)" }.joined(separator: "\n") + "\n"
    }

    func start() {
        guard server == nil else { return }
        let key = "openBikeControlDeviceID"
        let saved = defaults.string(forKey: key).flatMap(UUID.init(uuidString:))
        let id = saved ?? UUID()
        if saved == nil { defaults.set(id.uuidString, forKey: key) }

        let server = makeServer(id) { [weak self] event in self?.receive(event) }
        do {
            try server.start(advertise: true)
            self.server = server
            running = true
            networkStatus = "Starting"
            record("Bridge started in \(mode.title.lowercased()) mode")
            connectControllers()
        } catch {
            networkStatus = "Could not start"
            record("OpenBikeControl listener could not start")
        }
    }

    func stop() {
        guard let server else { return }
        release?.cancel()
        release = nil
        testingShift = false
        disconnectControllers()
        server.stop()
        self.server = nil
        running = false
        clientCount = 0
        networkStatus = "Stopped"
        record("Bridge stopped")
    }

    func connectControllers() {
        guard let server, bluetoothPower == nil else { return }
        let enabledSides: Set<ClickSide> = mode.leftMode == nil ? [.right] : [.right, .left]
        let bluetooth = ClickBluetooth(sides: enabledSides, leftMode: mode.leftMode ?? .standard,
                                      onAvailability: { [weak self] availability in
            self?.availability = availability
            self?.record("Bluetooth \(availability.rawValue)")
        }, onState: { [weak self] side, state in
            self?.receive(state, from: side)
        }, onEvent: { [weak self, weak server] event in
            var elapsed: Duration?
            server?.routeShift(event) { elapsed = $0 }
            self?.receive(event, elapsed: elapsed)
        })
        let observer = makeObserver(bluetooth)
        bluetoothPower = observer
        controllersEnabled = true
        observer.start()
        record("Scanning for controllers")
    }

    func disconnectControllers() {
        guard let bluetoothPower else { return }
        bluetoothPower.stop()
        self.bluetoothPower = nil
        controllersEnabled = false
        availability = .unknown
        sides.removeAll()
        lastButton = nil
        lastRestart = nil
        restartDeadline = nil
        record("Controllers disconnected")
    }

    func resetControllers() {
        disconnectControllers()
        connectControllers()
    }

    func testShift(_ shift: OpenBikeControlShift) {
        guard let server, !testingShift else { return }
        guard server.button(shift, pressed: true) > 0 else {
            record("No connected app accepted the test shift")
            return
        }
        testingShift = true
        record(shift == .up ? "Test shift up sent" : "Test shift down sent")
        let work = DispatchWorkItem { [weak self, weak server] in
            guard let self, let server, self.server === server else { return }
            server.button(shift, pressed: false)
            self.testingShift = false
            self.release = nil
        }
        release = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(100), execute: work)
    }

    @discardableResult
    func record(_ message: String) -> UUID {
        let entry = BridgeLogEntry(message: message)
        log.append(entry)
        if log.count > 150 { log.removeFirst(log.count - 150) }
        return entry.id
    }

    func receive(_ state: ClickConnectionState, from side: ClickSide) {
        sides[side] = state
        recordControllerState(state, from: side)
        guard side == .left, mode == .leftRestart else { return }
        switch state {
        case .awaitingInput:
            restartDeadline = ContinuousClock.now.advanced(by: ClickLeftMode.restartInterval)
        case .ready:
            break
        default:
            restartDeadline = nil
            if state == .restarting { lastRestart = Date() }
        }
    }

    private func recordControllerState(_ state: ClickConnectionState, from side: ClickSide) {
        let message = "\(side.rawValue.capitalized) \(state.displayName)"
        switch state {
        case .error(.discoveryTimedOut):
            if let entryID = discoveryTimeoutEntries[side],
               let index = log.firstIndex(where: { $0.id == entryID }) {
                log[index].recordRepeat()
            } else {
                discoveryTimeoutEntries[side] = record(message)
            }
        case .reconnecting where discoveryTimeoutEntries[side] != nil:
            break
        default:
            discoveryTimeoutEntries.removeValue(forKey: side)
            record(message)
        }
    }

    func receive(_ event: ClickEvent, elapsed: Duration?) {
        let button: String
        switch event.button {
        case .rightPlus: button = "+"
        case .leftMinus: button = "−"
        default: button = String(describing: event.button).uppercased()
        }
        let label = "\(event.side.rawValue.capitalized) \(button)"
        if event.phase == .press { lastButton = label }
        let timing = elapsed.map { duration in
            let parts = duration.components
            let ms = Double(parts.seconds) * 1000 + Double(parts.attoseconds) / 1e15
            return String(format: " (report to queue %.3f ms)", locale: Locale(identifier: "en_US_POSIX"), ms)
        } ?? ""
        record("\(label) \(event.phase.rawValue)\(timing)")
    }

    private func receive(_ event: OpenBikeControlServer.Event) {
        switch event {
        case .listening:
            networkStatus = "Waiting for MyWhoosh"
            record("OpenBikeControl listener ready")
        case .advertising:
            record("OpenBikeControl Bonjour service advertised")
        case .advertisementRemoved:
            record("OpenBikeControl Bonjour service removed")
        case let .clients(count):
            clientCount = count
            networkStatus = count > 0 ? "Client connected" : "Waiting for MyWhoosh"
            record("OpenBikeControl clients connected: \(count)")
        case .capabilitiesUpdated:
            record("OpenBikeControl app capabilities received")
        case let .invalidMessage(error):
            record("OpenBikeControl rejected a message (\(error))")
        case .waiting:
            networkStatus = "Waiting for network"
        case .failed:
            stop()
            networkStatus = "Listener failed"
            record("OpenBikeControl listener failed")
        }
    }
}

extension ClickConnectionState {
    var displayName: String {
        switch self {
        case .disconnected: "Disconnected"
        case .discovered: "Found"
        case .connecting: "Connecting"
        case .handshaking: "Handshaking"
        case .awaitingInput: "Waiting for button"
        case .ready: "Ready"
        case .restarting: "Restarting"
        case .reconnecting: "Reconnecting"
        case let .error(reason): "Error (\(reason.rawValue))"
        }
    }
}
