import SwiftUI

@MainActor
final class ClickBridgeDelegate: NSObject, NSApplicationDelegate {
    let model = BridgeModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
    }
}

@main
struct ClickBridgeApplication: App {
    @NSApplicationDelegateAdaptor(ClickBridgeDelegate.self) private var delegate

    var body: some Scene {
        Window("ClickBridge", id: "controls") {
            BridgeWindow(model: delegate.model)
        }
        .defaultSize(width: 520, height: 490)

        MenuBarExtra {
            BridgeMenu(model: delegate.model)
        } label: {
            Image(nsImage: ShiftMark.menuIcon)
                .accessibilityLabel("ClickBridge")
        }
    }
}

private struct BridgeMenu: View {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var model: BridgeModel

    var body: some View {
        Text(model.networkStatus)
        Button("Open ClickBridge") {
            openWindow(id: "controls")
            NSApp.activate()
        }
        Divider()
        if model.running {
            Button("Stop Bridge", action: model.stop)
        } else {
            Button("Start Bridge", action: model.start)
        }
        Button("Quit ClickBridge") { NSApp.terminate(nil) }
    }
}
