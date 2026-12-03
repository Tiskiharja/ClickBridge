import ClickBridgeCore
import Foundation

final class OpenBikeControlDiagnostic {
    private let server: OpenBikeControlServer
    private var bluetooth: ClickBluetooth?
    private var held: OpenBikeControlShift?
    private var release: DispatchWorkItem?

    init(loopback: Bool) {
        let id: UUID
        if loopback {
            id = UUID()
        } else {
            let key = "openBikeControlDeviceID"
            let saved = UserDefaults.standard.string(forKey: key).flatMap(UUID.init(uuidString:))
            id = saved ?? UUID()
            if saved == nil { UserDefaults.standard.set(id.uuidString, forKey: key) }
        }
        server = OpenBikeControlServer(id: id) { event in
            switch event {
            case let .listening(port): print("OpenBikeControl: listening on port \(port)")
            case .advertising: print("OpenBikeControl: advertising _openbikecontrol._tcp")
            case .advertisementRemoved: print("OpenBikeControl: advertisement removed")
            case let .clients(count): print("OpenBikeControl: \(count) connected")
            case .capabilitiesUpdated: print("OpenBikeControl: app capabilities received")
            case let .invalidMessage(error):
                print("OpenBikeControl: invalid incoming message (\(Self.describe(error)))")
            case .waiting: print("OpenBikeControl: waiting for network")
            case .failed:
                FileHandle.standardError.write(Data("OpenBikeControl listener failed.\n".utf8))
                exit(1)
            }
        }
    }

    private static func describe(_ error: OpenBikeControlInputError) -> String {
        switch error {
        case let .unexpectedType(type, offset):
            return "unexpected type \(String(format: "0x%02X", type)) at stream offset \(offset)"
        case let .unsupportedVersion(version):
            return "unsupported app-info format version \(version)"
        case let .invalidAppInfoLength(length):
            return "app-info string length \(length) exceeds 32 bytes"
        case .invalidAppInfoUTF8:
            return "app-info string contains invalid UTF-8"
        case let .incompleteMessage(type, count):
            return "connection ended with \(count) buffered bytes for type \(String(format: "0x%02X", type))"
        }
    }

    func start(loopback: Bool, bridge: Bool) throws {
        try server.start(advertise: !loopback)
        if bridge {
            startRightController()
            return
        }
        print("Enter up or down for a test shift, or quit to stop.")
        DispatchQueue.global().async { [weak self] in
            while let line = readLine() {
                let command = line.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                DispatchQueue.main.async { [weak self] in self?.handle(command) }
                if command == "quit" { return }
            }
            DispatchQueue.main.async { [weak self] in self?.finish() }
        }
    }

    private func startRightController() {
        let bluetooth = ClickBluetooth(sides: [.right], onAvailability: { state in
            print("Bluetooth: \(state.rawValue)")
        }, onState: { side, state in
            print("\(side.rawValue): \(state)")
        }, onEvent: { [weak self] event in
            reportClickEvent(event)
            if let count = self?.server.routeRightShift(event), count == 0, event.phase == .press {
                print("No connected app accepts this shift.")
            }
        })
        self.bluetooth = bluetooth
        print("Wake the right Click V2. Press Control-C to stop the bridge.")
        bluetooth.start()
    }

    func stop() {
        bluetooth?.stop()
        bluetooth = nil
        release?.cancel()
        release = nil
        held = nil
        server.stop()
    }

    private func finish() {
        stop()
        exit(0)
    }

    private func handle(_ command: String) {
        switch command {
        case "up": tap(.up)
        case "down": tap(.down)
        case "quit": finish()
        case "": break
        default: print("Enter up, down, or quit.")
        }
    }

    private func tap(_ shift: OpenBikeControlShift) {
        guard held == nil else {
            print("Wait for the current test shift to finish.")
            return
        }
        let count = server.button(shift, pressed: true)
        guard count > 0 else {
            print("No connected app accepts this shift.")
            return
        }
        held = shift
        let release = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.server.button(shift, pressed: false)
            self.held = nil
            self.release = nil
        }
        self.release = release
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(100), execute: release)
    }
}
