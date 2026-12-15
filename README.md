# ClickBridge

ClickBridge lets you use Zwift Click V2 controllers for virtual shifting in MyWhoosh on the same Mac. It reads the controllers over Bluetooth and sends button events over OpenBikeControl. Pair your smart trainer directly with MyWhoosh, which controls trainer resistance.

## Getting started

You’ll need macOS 14 or later, Xcode with first-launch setup completed, MyWhoosh, and a Zwift Click V2 controller.

1. Clone or download this repository from GitHub. From the project folder in Terminal, build and launch the app:

   ```sh
   DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build
   .build/debug/clickbridge-app
   ```

2. Choose **Right only** and click **Start Bridge**. Allow Bluetooth and local network access if prompted, then wake the right controller.
3. Allow **Local Network** access for MyWhoosh so it can discover and connect to ClickBridge over OpenBikeControl. In MyWhoosh’s pairing screen, select **OpenBikeControl** and pair **ClickBridge**. Pair your trainer directly in MyWhoosh and enable virtual shifting.
4. Once the controller shows **Ready**, try right **+** to shift up and **B** to shift down. If it’s waiting for a button, tap and release once to establish the button state.

To try both controllers, stop the bridge and select **Both with left restart** before starting again. Left **−** shifts down. The left controller restarts periodically, and its first tap after reconnect can be used to establish button state.

## Build a macOS app bundle

From the repository, run:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer scripts/build-macos.sh --zip
```

Open the printed `ClickBridge.app` path in Finder. Omit `--zip` if you only need the app. Each build goes into a new folder under `artifacts/` and targets the architecture of the build Mac. The script ad-hoc signs the app for local testing. The result is unnotarized. For a first tester, use the build-from-source instructions above if macOS blocks a downloaded copy.

## Project status

ClickBridge is an early **build-from-source preview**. A 60-minute right-only ride passed in the macOS app. Both controllers worked in the macOS app and on a separate 60-minute CLI ride. The CLI ride had occasional missed first taps on the left after reconnect. The MyWhoosh integration was tested with version 6.3.0.

The locally built app opened in Finder and worked with both controllers on the test Mac. A notarized distribution build is pending. A short follow-up test passed with the restart countdown, test shifts and controller reconnection controls. Sleep/wake, MyWhoosh reconnection and menu actions still need hands-on testing. These rides used controllers that had never been activated through Zwift. If you try ClickBridge, share your macOS and MyWhoosh versions, which mode you used, and what worked or failed. The app’s **Export Log** button can help with troubleshooting. [Hardware testing guide](docs/HARDWARE_TESTING.md)

ClickBridge is [MIT licensed](LICENSE). See the [third-party notices](THIRD_PARTY_NOTICES.md) for upstream credits.
