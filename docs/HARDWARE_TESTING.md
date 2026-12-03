# Hardware testing

## M1 — Click V2 Bluetooth diagnostics

The user ran the diagnostic with both controllers and supplied the terminal output. Both sides progressed through discovery, connection, handshake and readiness. Before the Bluetooth power cycle, the right sent paired presses and releases for `a`, `z`, `y` and `b`, and the left sent paired presses and releases for all four D-pad directions. Both sides rediscovered and returned to ready after Bluetooth was restored. The left reported two D-pad taps and the right reported `a` and `b` again. The supplied trace showed no unmatched releases or repeated presses without releases. Control-C disconnected both sides.

The trace establishes physical dual-controller input and Bluetooth power-cycle recovery. It contains no `rightPlus` or `leftMinus` lines and does not establish a held-button trial, firmware versions or the trainer's power state. The remaining shift-button checks can be run with the procedure below.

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
