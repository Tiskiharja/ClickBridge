# Hardware testing

## M1 — Click V2 Bluetooth diagnostics

Physical results are pending for both controllers. The standalone fixtures cover digital decoding, connection state transitions, and simulated button events. Use this procedure to verify the CoreBluetooth path on the Mac with the controllers.

1. Quit Zwift and other apps using the controllers. Switch off the trainer. From the repository root build the diagnostic:

   ```sh
   CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache" swift build --build-system native --disable-sandbox
   .build/debug/clickbridge-diagnostic
   ```

2. Allow Bluetooth access if prompted. Expect `Bluetooth: poweredOn`. Wake the right controller. Expect `right: discovered`, `right: connecting`, `right: handshaking`, and `right: awaitingInput`. A valid button report changes the state to `right: ready`. Tap and release `+` once to establish the input baseline if needed, then tap `+` and `B` separately. Expect one `press` and one `release` for `rightPlus` and `b` per tap. Hold `+` for several seconds and verify that it does not repeat.
3. Wake the left controller while the right is connected. Expect the same state sequence for `left`. Tap and release `−` to establish the baseline if needed, then tap it again. Expect `leftMinus press` and `leftMinus release` from the left controller. Alternate taps on both sides and look for duplicate or opposite-side events. Run these checks soon after connecting because the left restart workaround belongs to M4.
4. Switch Bluetooth off and back on. Expect `poweredOff` and disconnected entries for the active sides, followed by rediscovery when Bluetooth is on and the controllers are awake. Leave the buttons untouched during reconnection and confirm that no press occurs until a deliberate tap. Press Control-C to stop the diagnostic.
5. Record macOS and controller firmware versions if available, the state and event lines for each observed result, and any missing input or connection errors. The diagnostic omits raw data and device identifiers. If the diagnostic prints `Bluetooth: unauthorized`, enable Bluetooth access for the responsible app in **System Settings → Privacy & Security → Bluetooth**, then relaunch it.

## Offline verification

The shared fixture tables can also run without an XCTest installation:

```sh
mkdir -p .build
swiftc -module-cache-path .build/module-cache -D CLICKBRIDGE_STANDALONE_TESTS \
  Sources/ClickBridgeCore/*.swift Tests/ClickBridgeCoreTests/*.swift \
  -o .build/clickbridge-tests
.build/clickbridge-tests
```

Expect seven advertisement cases, 13 notification cases, and 13 session checks to pass. The diagnostic's `--help` path runs without starting Bluetooth.
