import Foundation
import Network

/// Local OpenBikeControl TCP service. Create, start and stop on the main queue.
public final class OpenBikeControlServer {
    public enum Event: Equatable, Sendable {
        case listening(port: UInt16)
        case advertising
        case advertisementRemoved
        case clients(Int)
        case capabilitiesUpdated
        case invalidMessage(OpenBikeControlInputError)
        case waiting
        case failed
    }

    private let id: UUID
    private let onEvent: (Event) -> Void
    private var listener: NWListener?
    private var clients: [ObjectIdentifier: OpenBikeControlPeer] = [:]
    private var statusTimer: DispatchSourceTimer?

    public init(id: UUID, onEvent: @escaping (Event) -> Void) {
        self.id = id
        self.onEvent = onEvent
    }

    deinit {
        statusTimer?.cancel()
        listener?.cancel()
    }

    /// Set advertise to false for an isolated IPv4 loopback diagnostic.
    public func start(advertise: Bool = true) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard listener == nil else { return }
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let parameters = NWParameters(tls: nil, tcp: tcp)
        if !advertise {
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        }
        let listener = try NWListener(using: parameters)
        if advertise {
            listener.service = .init(name: "ClickBridge", type: OpenBikeControl.serviceType, domain: "local.",
                                     txtRecord: NWTXTRecord(OpenBikeControl.txtRecord(id: id)))
            listener.serviceRegistrationUpdateHandler = { [weak self, weak listener] change in
                guard let self, let listener, self.listener === listener else { return }
                switch change {
                case .add: self.onEvent(.advertising)
                case .remove: self.onEvent(.advertisementRemoved)
                @unknown default: break
                }
            }
        }
        listener.stateUpdateHandler = { [weak self, weak listener] state in
            guard let self, let listener, self.listener === listener else { return }
            switch state {
            case .ready:
                guard let port = listener.port?.rawValue else { return }
                self.onEvent(.listening(port: port))
            case .waiting:
                self.onEvent(.waiting)
            case .failed, .cancelled:
                self.stop()
                self.onEvent(.failed)
            default: break
            }
        }
        listener.newConnectionHandler = { [weak self, weak listener] connection in
            guard let self, let listener, self.listener === listener else {
                connection.cancel()
                return
            }
            self.accept(connection)
        }
        self.listener = listener
        listener.start(queue: .main)

        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 45, repeating: 45)
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            for client in self.clients.values where client.ready {
                client.send(OpenBikeControl.status(ready: true))
            }
        }
        statusTimer = timer
        timer.resume()
    }

    public func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        let wasConnected = clients.values.contains(where: \.ready)
        listener?.cancel()
        listener = nil
        statusTimer?.cancel()
        statusTimer = nil
        let existing = clients
        clients.removeAll()
        for client in existing.values { client.close() }
        if wasConnected { onEvent(.clients(0)) }
    }

    /// Broadcasts an edge to currently connected clients that support the action.
    /// Returns the number of clients to which the edge was sent.
    @discardableResult
    public func button(_ shift: OpenBikeControlShift, pressed: Bool) -> Int {
        button(shift, pressed: pressed, source: .synthetic)
    }

    @discardableResult
    func button(_ shift: OpenBikeControlShift, pressed: Bool, source: OpenBikeControlShiftSource) -> Int {
        dispatchPrecondition(condition: .onQueue(.main))
        var sent = 0
        for client in clients.values where client.ready {
            if client.button(shift, pressed: pressed, source: source) { sent += 1 }
        }
        return sent
    }

    private func accept(_ connection: NWConnection) {
        guard clients.count < 4 else {
            connection.cancel()
            return
        }
        let key = ObjectIdentifier(connection)
        let client = OpenBikeControlPeer(connection: connection, onReady: { [weak self] in
            self?.reportClientCount()
        }, onClose: { [weak self] wasReady in
            guard let self, self.clients.removeValue(forKey: key) != nil else { return }
            if wasReady { self.reportClientCount() }
        }, onEvent: onEvent)
        clients[key] = client
        client.start()
    }

    private func reportClientCount() {
        onEvent(.clients(clients.values.filter(\.ready).count))
    }
}

private final class OpenBikeControlPeer {
    private let connection: NWConnection
    private let onReady: () -> Void
    private let onClose: (Bool) -> Void
    private let onEvent: (OpenBikeControlServer.Event) -> Void
    private var reader = OpenBikeControlReader()
    private var state = OpenBikeControlClientState()
    private var pendingWrites = 0
    private var closed = false
    private var setupTimeout: DispatchWorkItem?
    private(set) var ready = false

    init(connection: NWConnection, onReady: @escaping () -> Void, onClose: @escaping (Bool) -> Void,
         onEvent: @escaping (OpenBikeControlServer.Event) -> Void) {
        self.connection = connection
        self.onReady = onReady
        self.onClose = onClose
        self.onEvent = onEvent
    }

    deinit {
        setupTimeout?.cancel()
        connection.cancel()
    }

    func start() {
        let timeout = DispatchWorkItem { [weak self] in self?.close() }
        setupTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: timeout)
        connection.stateUpdateHandler = { [weak self] state in
            guard let self, !self.closed else { return }
            switch state {
            case .ready:
                guard !self.ready else { return }
                guard self.isSameMac else {
                    self.close()
                    return
                }
                self.setupTimeout?.cancel()
                self.setupTimeout = nil
                self.ready = true
                self.send(OpenBikeControl.status(ready: true))
                self.receive()
                self.onReady()
            case .failed, .cancelled:
                self.close()
            default: break
            }
        }
        connection.start(queue: .main)
    }

    func close() {
        guard !closed else { return }
        let wasReady = ready
        closed = true
        ready = false
        setupTimeout?.cancel()
        setupTimeout = nil
        connection.stateUpdateHandler = nil
        connection.cancel()
        onClose(wasReady)
    }

    func button(_ shift: OpenBikeControlShift, pressed: Bool, source: OpenBikeControlShiftSource) -> Bool {
        guard let frame = state.button(shift, pressed: pressed, source: source) else { return false }
        return send(frame)
    }

    @discardableResult
    func send(_ frame: Data) -> Bool {
        guard !closed else { return false }
        guard pendingWrites < 64 else {
            close()
            return false
        }
        pendingWrites += 1
        connection.send(content: frame, completion: .contentProcessed { [weak self] error in
            guard let self, !self.closed else { return }
            self.pendingWrites -= 1
            if error != nil { self.close() }
        })
        return true
    }

    private var isSameMac: Bool {
        guard let path = connection.currentPath else { return false }
        if path.usesInterfaceType(.loopback) { return true }
        guard case let .hostPort(local, _) = path.localEndpoint,
              case let .hostPort(remote, _) = path.remoteEndpoint else { return false }
        return local == remote
    }

    private func receive() {
        guard !closed else { return }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1024) { [weak self] data, _, done, error in
            guard let self, !self.closed else { return }
            if error != nil {
                self.close()
                return
            }
            do {
                for message in try self.reader.receive(data ?? Data()) {
                    for frame in self.state.apply(message) { self.send(frame) }
                    if case .appInfo = message, !self.closed { self.onEvent(.capabilitiesUpdated) }
                }
                if done { try self.reader.finish() }
            } catch {
                if let failure = error as? OpenBikeControlInputError {
                    self.onEvent(.invalidMessage(failure))
                }
                self.close()
                return
            }
            if done {
                self.close()
            } else {
                self.receive()
            }
        }
    }
}
