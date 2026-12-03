import ClickBridgeCore
import SwiftUI
import UniformTypeIdentifiers

struct BridgeWindow: View {
    @ObservedObject var model: BridgeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Picker("Mode", selection: $model.mode) {
                    ForEach(BridgeMode.allCases) { mode in Text(mode.title).tag(mode) }
                }
                .disabled(model.running)

                Spacer()

                Button(model.running ? "Stop Bridge" : "Start Bridge") {
                    if model.running { model.stop() } else { model.start() }
                }
                .buttonStyle(.borderedProminent)
            }

            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 6) {
                statusRow("OpenBikeControl", model.networkStatus, active: model.clientCount > 0)
                statusRow("Bluetooth", bluetoothStatus, active: model.availability == .poweredOn)
                statusRow("Right controller", controllerStatus(.right), active: model.sides[.right] == .ready)
                statusRow("Left controller", controllerStatus(.left), active: model.sides[.left] == .ready)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 9))

            HStack {
                Button(model.controllersEnabled ? "Disconnect Controllers" : "Scan & Connect") {
                    if model.controllersEnabled { model.disconnectControllers() } else { model.connectControllers() }
                }
                Button("Reset Connections", action: model.resetControllers)
                    .disabled(!model.controllersEnabled)
                Spacer()
                Button("Test Down") { model.testShift(.down) }
                    .disabled(model.clientCount == 0 || model.testingShift)
                Button("Test Up") { model.testShift(.up) }
                    .disabled(model.clientCount == 0 || model.testingShift)
            }
            .disabled(!model.running)

            if model.lastButton != nil || showRestartStatus {
                HStack(spacing: 16) {
                    if let button = model.lastButton {
                        Text("Last button: \(button)")
                    }
                    if showRestartStatus { restartStatus }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            HStack {
                Text("Diagnostics").font(.headline)
                Spacer()
                Button("Export Log") { model.exportingLog = true }
                    .disabled(model.log.isEmpty)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 5) {
                    if model.log.isEmpty { Text("No events yet").foregroundStyle(.secondary) }
                    ForEach(model.log.reversed()) { entry in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(entry.time, style: .time)
                                .foregroundStyle(.secondary)
                                .font(.system(.caption, design: .monospaced))
                            Text(entry.message)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .textSelection(.enabled)
            }
            .frame(minHeight: 125)
            .background(.quaternary.opacity(0.40), in: RoundedRectangle(cornerRadius: 9))
        }
        .padding(18)
        .frame(minWidth: 520, minHeight: 400)
        .fileExporter(isPresented: $model.exportingLog, document: BridgeLogDocument(text: model.logText),
                      contentType: .plainText, defaultFilename: "ClickBridge.log") { result in
            if case .failure = result { model.record("Log export failed") }
        }
    }

    private var showRestartStatus: Bool {
        model.mode == .leftRestart && (model.restartDeadline != nil || model.lastRestart != nil)
    }

    private var restartStatus: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            if let deadline = model.restartDeadline {
                let seconds = deadline.sinceNow.components.seconds
                Text(seconds > 0 ? "Left restart in \(seconds + 1)s" : "Left restart due")
                    .monospacedDigit()
            }
            if let last = model.lastRestart {
                Text("Last reset request: \(last.formatted(.dateTime.hour().minute().second()))")
            }
        }
    }

    private var bluetoothStatus: String {
        guard model.controllersEnabled else { return "Stopped" }
        return switch model.availability {
        case .poweredOn: "On"
        case .poweredOff: "Off"
        case .unauthorized: "Permission needed"
        case .unsupported: "Unsupported"
        case .resetting: "Resetting"
        case .unknown: "Starting"
        }
    }

    private func controllerStatus(_ side: ClickSide) -> String {
        if side == .left, model.mode == .rightOnly { return "Disabled" }
        guard model.controllersEnabled else { return "Disconnected" }
        guard model.availability == .poweredOn else { return "Waiting for Bluetooth" }
        return model.sides[side]?.displayName ?? "Scanning"
    }

    private func statusRow(_ label: String, _ detail: String, active: Bool) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            HStack(spacing: 7) {
                Circle().fill(active ? Color.green : Color.secondary.opacity(0.5))
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(detail)
            }
        }
    }
}

private extension ContinuousClock.Instant {
    var sinceNow: Duration { ContinuousClock.now.duration(to: self) }
}

private struct BridgeLogDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    let text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents,
              let text = String(data: bytes, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        self.text = text
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
