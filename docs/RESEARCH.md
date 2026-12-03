# Upstream research

Reviewed 2026-12-03. The user supplied three clean sibling checkouts. Source, license evidence and example paths were verified against their recorded commits.

| Upstream | Commit | License evidence |
| --- | --- | --- |
| [TrainerHUD](https://github.com/hugoBourretDesmarais/TrainerHUD) | `fd57f0eb1dd2e15a734e0e976ff6eb7fcb7e3df0` | [MIT, Hugo Bourret-Desmarais, 2026](https://raw.githubusercontent.com/hugoBourretDesmarais/TrainerHUD/master/LICENSE) |
| [FreeBikeControl](https://github.com/grachpower/free-bike-control) | `9b3e850b2d917866a49e912d73f88928c178b02e` | The public root lists no license file or GitHub license designation. Reuse permission is unverified. |
| [OpenBikeControl protocol](https://github.com/OpenBikeControl/openbikecontrol-protocol) | `2cfc96d95d0c9e3e893963652176728504d81d4b` | [MIT, OpenBikeControl Protocol Contributors, 2024](https://raw.githubusercontent.com/OpenBikeControl/openbikecontrol-protocol/main/LICENSE) |

## TrainerHUD

The actual [Package.swift](https://raw.githubusercontent.com/hugoBourretDesmarais/TrainerHUD/master/Package.swift) declares a Swift 5.9 tools baseline, Swift 5 language mode, macOS 14 and one executable target at `Sources/TrainerHUD`. It declares no dependencies and no SwiftPM test target. The upstream README documents `swift build && .build/debug/TrainerHUD --selftest` for captured packet checks. `App/main.swift` exits through `SelfTest.run()` before initializing AppKit or Bluetooth. `Util/SelfTest.swift` covers the shared digital bitmap parser, RideOn recognition and manufacturer side detection. Its V1 keypad and trainer fixtures are outside ClickBridge's scope. Its device-info fixture contains a serial and is unsuitable for reuse here.

The [build script](https://raw.githubusercontent.com/hugoBourretDesmarais/TrainerHUD/master/scripts/build-app.sh) takes a build configuration, emits `build/TrainerHUD.app` and supplies Bluetooth usage descriptions. It prefers a named signing identity if present and otherwise uses ad-hoc signing. Its pipeline can mask a build failure if a stale binary exists. The [install script](https://raw.githubusercontent.com/hugoBourretDesmarais/TrainerHUD/master/scripts/install.sh) stops an existing process and replaces the copy in Applications. Use a fresh checkout for testing and keep the app in its build folder.

All Swift paths here are relative to `Sources/TrainerHUD`.

- `BLE/BLEManager.swift` scans for the legacy Zwift service and `FC82` alongside other cycling services. `Zwift/ZwiftProtocol.swift` defines the legacy service as `00000001-19CA-4651-86E5-FA29DCDD09D1`. The async notify, sync RX and sync TX characteristics share that suffix with prefixes `00000002`, `00000003` and `00000004` respectively. `ZwiftDeviceType.from(manufacturerData:)` checks the little-endian company ID `0x094A` and then type byte `0x0A` for right or `0x0B` for left. The controller handler can also identify the type using serial prefix or device-info product ID.
- `BLE/ControllerDevice.swift` subscribes to async and sync TX, then writes ASCII `RideOn` to sync RX. It tries up to three times with five seconds between attempts. It accepts a sync response beginning with `RideOn` and warns if the response carries a public key because its encrypted handshake is unimplemented.
- `ZwiftMessages.parseControllerNotification` decodes async opcode `0x23` with an active-low protobuf field 1 varint bitmap. Right plus is mask `0x1000`, right B is `0x0020`, and left minus is `0x0100`. The Swift fixture data exercises these masks through the shared Ride parser. `App/Session.swift` filters relayed right-hand buttons from the left puck when the right puck is connected. ClickBridge should take right-hand actions from the right connection.
- `scheduleRestart()` starts a one-shot 50-second timer at left handshake completion and writes a single `0x18` reset opcode to sync RX. `BLEManager.retry` attempts to reconnect the desired peripheral after one second on disconnect. The restarted connection rediscovers and resubscribes. `onHandshake()` separately writes `FF 04 00` in the upstream manual activation mode.
- TrainerHUD marks ready on handshake and can decode a missing bitmap as idle. ClickBridge's readiness and malformed-input tests need a successfully decoded button packet. TrainerHUD reports compatibility with a Van Rysel D500 V2 setup. The current controllers, their firmware, and the reported timeout and restart behavior remain to be tested.

## OpenBikeControl

[MDNS.md](https://github.com/OpenBikeControl/openbikecontrol-protocol/blob/main/MDNS.md) defines TCP discovery with `_openbikecontrol._tcp.local.`. The published TXT keys are `version` (currently `1`), `id`, `name`, `service-uuids`, `manufacturer` and `model`. The app initiates the TCP connection. The app-information message `0x04` carries a format version, length-prefixed UTF-8 identity and version, and a count-prefixed button list. A zero count or absent app information means all buttons are supported. The spec also defines fixed-width device status and haptic messages.

The pinned `examples/python/mock_device_tcp.py` sends one ID/state pair per button state message. Shift Up and Shift Down have IDs `0x01` and `0x02` in `PROTOCOL.md`. The mock reads inbound haptic and app-info fields using exact byte counts. The pinned `tcp_trainer_app.py` and `mdns_trainer_app.py` consume a variable-length button payload via `read(128)`, which can split records or combine adjacent records. The public button-state format carries no count or length. M2 can emit the mock's single-pair records, parse the bounded inbound formats and verify the wire behavior through a mock client and MyWhoosh. The spec's older mock example link names a file absent from the pinned tree.

## Compatibility evidence

- BikeControl independently reports that its restart mode drops left input for roughly 1–2 seconds about once a minute, with right input unaffected. Its firmware 1.1 and 1.2 statement refers to manual activation and establishes no restart-mode result for the user's units. [BikeControl Click V2 guide](https://bikecontrol.app/blog/zwift-click-v2-with-other-trainer-apps/)
- FreeBikeControl documents a MyWhoosh pairing flow in which the user selects OpenBikeControl, connects the trainer directly to MyWhoosh and enables virtual shifting. MyWhoosh documents MyShift and its on-screen gear display. Both the exact Mac app version and a real gear change need checking. [FreeBikeControl workflow](https://github.com/grachpower/free-bike-control#readme) · [MyWhoosh MyShift](https://mywhoosh.com/myshift-mywhooshs-virtual-shifting-explained/)
- Local environment reports Apple Silicon, macOS 27.2.1 (26B131), Apple Swift 6.4.2 and Xcode Command Line Tools. Controller firmware, trainer model and real Bluetooth results are pending.

## M0.2 diagnostic

The three sibling checkout origins match the project references. To recheck a revision without network access, run `git -C ../TrainerHUD rev-parse HEAD`, substituting each checkout name. Run the TrainerHUD build in a temporary archive of pinned source to keep the sibling checkout read-only.

Run `swift build && .build/debug/TrainerHUD --selftest` from the archive root. Expect `ALL PASSED` and exit status 0. For a controller-only manual run:

1. Switch off the trainer and quit Zwift and other apps connected to the controllers. Run `./scripts/build-app.sh debug` from the archive root and open `build/TrainerHUD.app`. Allow Bluetooth.
2. In TrainerHUD's menu bar, open **Settings → Devices** and disable **Auto-connect remembered devices**. In **Settings → Controllers**, select **Don't use left puck**. Wake only the right controller and connect it as a controller through the menu bar's **Devices** menu.
3. In a terminal, run `tail -n 0 -F ~/Library/Logs/TrainerHUD/TrainerHUD.log`. Tap right `+` and then `B`. Expect a right handshake and distinct `pressed shiftUpRight` and `pressed b` entries.
4. Select **Restart loop (reboot every ~50 s)** in the controller settings before connecting the left controller. Wake it and connect it through **Devices**. Tap `−` shortly after handshake and again after reconnect. Expect `pressed shiftUpLeft`, a reset entry about 50 seconds after handshake, a disconnect and a new handshake. Repeat for two cycles and tap right-side buttons during the left reconnect to verify continuous right input.
5. If left input is absent or fails to resume, record that and stop the trial. Record firmware if visible, elapsed disconnect time and app versions. Keep firmware as shipped and share timing and button observations without serials, addresses or raw logs.

### Headless self-test on the local toolchain

SwiftPM's default build system failed to initialize. Its native build system, with SwiftPM's nested sandbox disabled inside the existing workspace sandbox, reached compilation and failed because the Command Line Tools did not provide the SwiftUIMacros plugin used by the app UI. The following headless command passed all 24 upstream assertions with `ALL PASSED` and exit status 0. Run it from ClickBridge:

```sh
trainerhud_source=../TrainerHUD/Sources/TrainerHUD
trainerhud_diagnostic=$(mktemp -d)
cat > "$trainerhud_diagnostic/main.swift" <<'SWIFT'
import Foundation
exit(SelfTest.run() ? 0 : 1)
SWIFT
CLANG_MODULE_CACHE_PATH="$trainerhud_diagnostic/cache" swiftc \
  -swift-version 5 -module-cache-path "$trainerhud_diagnostic/cache" \
  "$trainerhud_diagnostic/main.swift" \
  "$trainerhud_source/Util/SelfTest.swift" \
  "$trainerhud_source/Util/Protobuf.swift" \
  "$trainerhud_source/Zwift/ZwiftProtocol.swift" \
  "$trainerhud_source/BLE/Parsers.swift" \
  -o "$trainerhud_diagnostic/selftest" &&
  "$trainerhud_diagnostic/selftest"
```

OpenBikeControl's example codec checks ran with `PYTHONDONTWRITEBYTECODE=1 python3 ../openbikecontrol-protocol/examples/python/test_examples.py`. The codec checks passed. Optional discovery and BLE simulator cases were skipped because `zeroconf` and `bless` were unavailable.
