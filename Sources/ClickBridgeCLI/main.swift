import ClickBridgeCore
import Darwin
import Foundation

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["--help"] || arguments == ["-h"] {
    print("Usage: clickbridge-diagnostic\nScan for Click V2 controllers and print connection states and button events. Press Control-C to stop.")
    exit(0)
}
guard arguments.isEmpty else {
    FileHandle.standardError.write(Data("Usage: clickbridge-diagnostic [--help]\n".utf8))
    exit(64)
}

// Flush statuses immediately when piping diagnostics to a file.
setlinebuf(stdout)
let bluetooth = ClickBluetooth(onAvailability: { state in
    print("Bluetooth: \(state.rawValue)")
}, onState: { side, state in
    print("\(side.rawValue): \(state)")
}, onEvent: { event in
    print("\(event.timestamp) \(event.side.rawValue) \(event.button) \(event.phase.rawValue)")
})

let signals = [SIGINT, SIGTERM].map { number in
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
    source.setEventHandler {
        bluetooth.stop()
        exit(0)
    }
    source.resume()
    return source
}
bluetooth.start()
withExtendedLifetime(signals) { dispatchMain() }
