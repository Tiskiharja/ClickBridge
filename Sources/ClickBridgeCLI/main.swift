import ClickBridgeCore
import Darwin
import Foundation

let usage = "Usage: clickbridge-diagnostic [--openbikecontrol [--loopback]]"
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["--help"] || arguments == ["-h"] {
    print(usage)
    print("Run with no arguments to scan for Click V2 controllers and print button events.")
    print("Run with --openbikecontrol to send synthetic shifts to a local app over TCP.")
    print("Add --loopback to skip Bonjour and bind to 127.0.0.1 for a local mock client.")
    exit(0)
}

// Flush statuses immediately when piping diagnostics to a file.
setlinebuf(stdout)
let stop: () -> Void
switch arguments {
case []:
    let bluetooth = ClickBluetooth(onAvailability: { state in
        print("Bluetooth: \(state.rawValue)")
    }, onState: { side, state in
        print("\(side.rawValue): \(state)")
    }, onEvent: { event in
        print("\(event.timestamp) \(event.side.rawValue) \(event.button) \(event.phase.rawValue)")
    })
    bluetooth.start()
    stop = bluetooth.stop
case ["--openbikecontrol"], ["--openbikecontrol", "--loopback"]:
    let loopback = arguments.contains("--loopback")
    let diagnostic = OpenBikeControlDiagnostic(loopback: loopback)
    do {
        try diagnostic.start(loopback: loopback)
    } catch {
        FileHandle.standardError.write(Data("Could not start OpenBikeControl listener.\n".utf8))
        exit(1)
    }
    stop = diagnostic.stop
default:
    FileHandle.standardError.write(Data((usage + "\n").utf8))
    exit(64)
}

let signals = [SIGINT, SIGTERM].map { number in
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
    source.setEventHandler {
        stop()
        exit(0)
    }
    source.resume()
    return source
}
withExtendedLifetime(signals) { dispatchMain() }
