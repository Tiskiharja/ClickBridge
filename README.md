# ClickBridge

ClickBridge is an open-source macOS bridge that lets you use Zwift Click V2 controllers for virtual shifting in MyWhoosh. It reads the controllers over Bluetooth and sends button events to MyWhoosh on the same Mac via OpenBikeControl. Pair your smart trainer directly with MyWhoosh, which controls trainer resistance.

## Quick start

Build from source on macOS 14 or later with Xcode installed:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build
.build/debug/clickbridge-diagnostic --bridge
```

Wake your right Click V2, then pair **ClickBridge** under **OpenBikeControl** in MyWhoosh and enable virtual shifting. Right **+** shifts up and **B** shifts down. For both controllers, start the diagnostic with `--bridge --left-restart` instead. Left **−** shifts down, and the left controller periodically restarts and reconnects. The first tap after reconnect can establish button state without shifting.

The build also provides a SwiftUI control window and menu-bar controls. Stop the diagnostic before launching `.build/debug/clickbridge-app`.

## Status

Right-controller shifting and a 60-minute ride with both controllers in scheduled restart mode passed. The SwiftUI app also completed a right-only 60-minute ride by rider report. See the [hardware testing guide](docs/HARDWARE_TESTING.md) for results and test steps.

ClickBridge is [MIT licensed](LICENSE). See the [third-party notices](THIRD_PARTY_NOTICES.md) for upstream credits.
