# Hardware testing

## M1 — Click V2 Bluetooth diagnostics

The user ran the diagnostic with both controllers and supplied the terminal output. Both sides progressed through discovery, connection, handshake and readiness. Before the Bluetooth power cycle, the right sent paired presses and releases for `a`, `z`, `y` and `b`, and the left sent paired presses and releases for all four D-pad directions. Both sides rediscovered and returned to ready after Bluetooth was restored. The left reported two D-pad taps and the right reported `a` and `b` again. The supplied trace showed no unmatched releases or repeated presses without releases. Control-C disconnected both sides.

The first trace establishes physical dual-controller input and Bluetooth power-cycle recovery. The later M3 test verified right + and held-button behavior. The M4 short trial verified left − before and after restart. Firmware versions remain unknown.

1. Quit Zwift and other apps using the controllers. Switch off the trainer. From the repository root build the diagnostic:

   ```sh
   CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache" swift build --build-system native --disable-sandbox
   .build/debug/clickbridge-diagnostic
   ```

2. Allow Bluetooth access if prompted. Expect `Bluetooth: poweredOn`. Wake the right controller. Expect `right: discovered`, `right: connecting`, `right: handshaking`, and `right: awaitingInput`. A valid button report changes the state to `right: ready`. Tap and release `+` once to establish the input baseline if needed, then tap `+` and `B` separately. Expect one `press` and one `release` for `rightPlus` and `b` per tap. Hold `+` for several seconds and verify that it does not repeat.
3. Wake the left controller while the right is connected. Expect the same state sequence for `left`. Tap and release `−` to establish the baseline if needed, then tap it again. Expect `leftMinus press` and `leftMinus release` from the left controller. Alternate taps on both sides and look for duplicate or opposite-side events. Run these checks soon after connecting because the left restart workaround belongs to M4.
4. Switch Bluetooth off and back on. Expect `poweredOff` and disconnected entries for the active sides, followed by rediscovery when Bluetooth is on and the controllers are awake. Leave the buttons untouched during reconnection and confirm that no press occurs until a deliberate tap. Press Control-C to stop the diagnostic.
5. Record macOS and controller firmware versions if available, the state and event lines for each observed result, and any missing input or connection errors. The diagnostic omits raw data and device identifiers. If the diagnostic prints `Bluetooth: unauthorized`, enable Bluetooth access for the responsible app in **System Settings → Privacy & Security → Bluetooth**, then relaunch it.

## M2 — MyWhoosh with synthetic shifts

**Passed on MyWhoosh 6.3.0.** The user confirmed that both shift directions registered in the app. The diagnostic showed one connected client, received app capabilities, and stayed connected through the synthetic commands until Control-C. Exact gear numbers were not supplied. This test used the synthetic TCP path.

Local Bonjour browse and resolve passed on the Mac. A mock app connected to the advertised endpoint and received a synthetic press and release. MyWhoosh connected and sent its capability list during the first physical test. ClickBridge then rejected an incoming message on every connection attempt. Shifts could not be sent because the socket had already closed.

Follow-up runs identified type `0x00` at stream offset 32 after app capabilities and at offset 0 before app-info. The rebuilt diagnostic consumes this byte at either record boundary. The TCP mock negotiated capabilities and received a synthetic shift after sending zeros in both positions. If the diagnostic disconnects during a later trial, record the first complete `invalid incoming message (...)` line. The diagnostic omits packet payloads and endpoint addresses.

1. With MyWhoosh and ClickBridge on the same Mac, build and start the network diagnostic:

   ```sh
   CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache" swift build --build-system native --disable-sandbox
   .build/debug/clickbridge-diagnostic --openbikecontrol
   ```

   Expect a listening port and `OpenBikeControl: advertising _openbikecontrol._tcp`. Allow local network access if prompted. This mode does not start Bluetooth.

2. In another terminal, run:

   ```sh
   dns-sd -B _openbikecontrol._tcp local.
   ```

   Expect a `ClickBridge` service. Press Control-C, then run `dns-sd -L ClickBridge _openbikecontrol._tcp local.` to confirm that the service resolves to the diagnostic's port. If Bonjour renamed the service, use the displayed name. Press Control-C again after it resolves.

3. Allow **Local Network** access for MyWhoosh so it can discover and connect to ClickBridge. In MyWhoosh's pairing screen, select **OpenBikeControl** and pair **ClickBridge**. Expect `OpenBikeControl: 1 connected` in the diagnostic. MyWhoosh may send a capability list immediately after connecting.
4. Pair the controllable trainer directly in MyWhoosh, enable virtual shifting, and start a ride. Enter `up` and then `down` in the diagnostic, checking the displayed gear after each command. Test between the lowest and highest gears so both changes are observable. Expect one step up and one step down.
5. Record the MyWhoosh version, displayed gears before and after each command, and whether MyWhoosh paired with ClickBridge. Enter `quit` to stop the diagnostic.

## M3 — Shift from the right Click V2

The user confirmed that physical right `+` and `B` each changed the displayed gear by one in the expected direction. A multi-second hold yielded one shift, and `A` had no gear effect. The right BLE link briefly dropped, then returned to `ready` after the user pressed a button. The terminal showed no OpenBikeControl disconnect during that interval and later showed new right-button events. The trace does not identify the cause of the BLE drop or the trainer's pairing state.

The automated test sent synthetic BLE reports through the production router and received the expected up and down records over local TCP. The bridge only connects to identified Click V2 controllers and sends OpenBikeControl button states. The rider reported that the follow-up check passed when stopping ClickBridge. MyWhoosh retained trainer control. ClickBridge does not log trainer state.

1. Stop the synthetic diagnostic and any other app connected to the Click V2. Build and start the bridge:

   ```sh
   CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache" swift build --build-system native --disable-sandbox
   .build/debug/clickbridge-diagnostic --bridge
   ```

2. Wake the right controller and pair **ClickBridge** under **OpenBikeControl** in MyWhoosh. Expect `right: ready` and `OpenBikeControl: 1 connected`. If the right side is awaiting input, tap and release once to establish the button baseline.
3. With the trainer paired directly to MyWhoosh, enable virtual shifting and ride in a gear away from either limit. Tap the physical right `+` and then `B`. Expect one displayed gear step up and one down, with `rightPlus` and `b` press and release lines in the terminal. Hold `+` for several seconds to confirm it shifts just once. Tap `A` and confirm the gear stays put.
4. Record the displayed gear before and after each tap, the corresponding log lines, and the trainer connection in MyWhoosh. Press Control-C to stop the bridge.

## M4 — Test both controllers with scheduled left restarts

**60-minute ride passed.** The rider completed the follow-up ride with both controllers in scheduled left restart mode and reported smooth operation throughout. The rider also reported that the first left − tap sometimes did not shift, with subsequent taps working normally.

The supplied log spans about 65 minutes, including time before and after the ride. It shows 67 left restart requests and 66 completed BLE re-handshakes. The log ends during the final handshake. From reset request to `awaitingInput`, the median was 5.37 seconds and the range was 3.59–17.51 seconds. The median time from handshake completion to the next restart request was 52.50 seconds. The log shows right-button events during left reconnection and records no right BLE or OpenBikeControl disconnect.

After reconnect, the first valid button report establishes the held-button baseline. If the first report carries a press of left −, it can move the controller from `awaitingInput` to `ready` without shifting. This is consistent with the rider's observation. The baseline prevents a button held across a reconnect from causing a shift. The log does not capture physical taps it never received or identify which reported misses occurred during reconnect.

Start with two or three restart cycles before attempting the 60-minute ride. The mode is opt-in. The automated test covered the restart timer, left and right routing on the same TCP connection, held-button cleanup, and simulated sleep and wake. The user confirmed that both shift directions worked before and after the first left restart. The terminal showed two reset commands followed by automatic BLE reconnection and re-handshake. The right BLE and MyWhoosh TCP sessions remained connected until Control-C. Right events continued while the left was awaiting input after the first restart. A right press begun before the second restart released during that restart.

| Cycle | Handshake to restart request | Restart request to BLE disconnect | Restart request to handshake | Restart request to input ready |
| --- | ---: | ---: | ---: | ---: |
| 1 | 52.50 s | 0.16 s | 3.90 s | 9.69 s |
| 2 | 52.50 s | 0.18 s | 5.37 s | Trial stopped while awaiting input |

The first left input report arrived 5.79 seconds after the new handshake. Input readiness depends on when a valid report arrives. The rider confirmed that neither controller was ever activated through Zwift and that Zwift was absent from the test Mac. Button-to-message latency remains unverified.

1. Quit the old ClickBridge process and any other app connected to the controllers. To test operation without manual activation, leave Zwift closed and note if the controllers were recently activated there.
2. Build and start the dual-controller bridge:

   ```sh
   CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache" swift build --build-system native --disable-sandbox
   .build/debug/clickbridge-diagnostic --bridge --left-restart
   ```

3. Pair ClickBridge under **OpenBikeControl** in MyWhoosh, with the trainer connected directly to MyWhoosh. Wake both controllers. When both report `ready`, verify right `+` shifts up and left `−` shifts down. If a side is awaiting input, tap and release once to establish its input baseline.
4. About 50 seconds after the left handshake, watch for `left: restarting`, then disconnect, reconnect, handshake and readiness. Tap the right `+` or `B` during the left interruption and check that MyWhoosh shifts. After the left is ready again, tap `−` and check for one downshift. Look for any shift without a deliberate press.
5. Record the timestamped left states and which shifts worked during and after the interruption. The interval from `restarting` to `awaitingInput` captures the reboot and BLE setup. Record the additional interval to `ready` separately. If the diagnostic reports `restartTimedOut`, record that as a host reconnect after timeout. If the left stays unavailable, stop the trial and use `--bridge` for right-only operation.
6. If the initial cycles pass, repeat through a 60-minute ride. Record whether the left resumed after each restart, whether MyWhoosh or the right controller disconnected, any unexpected shifts, and how the trainer was paired. Use `--bridge --left-manual` only for a separate trial after prior manual activation in Zwift.

## M5 — macOS control window

The rider completed a 60-minute right-only ride in the SwiftUI app and reported that it worked as expected. Log export succeeded. The export held the latest 150 entries, all from a 36-minute span of repeated right-controller discovery timeouts and reconnect attempts. That window contained no shift or readiness entries. The rider confirmed the ride had already ended when the retries began. ClickBridge was left open while the bike was removed from the trainer and the rider cleaned up. The app now groups consecutive discovery timeouts per side so an extended retry loop uses one entry with a count and most recent occurrence.

The December 15 dual-controller app session worked like the preceding CLI tests by rider report. The bounded export covered the last 10 minutes and 8 seconds of logged events. It recorded 10 left restarts followed by completed Bluetooth handshakes, 22 right + presses and 26 left − presses. Right + events arrived during two left reconnects. The rider confirmed MyWhoosh was closed after the ride, which accounts for the final OpenBikeControl disconnect. One more left restart followed.

The rider reported that the December 15 short test passed, including the countdown, test shifts and controller controls. The 114-entry export spans 4 min 46 s. It records both test commands, one scheduled left restart with recovery in about five seconds, and two controller disconnect and scan cycles. Both controllers returned to Ready and sent shifts after each cycle. The OpenBikeControl client stayed connected until the bridge stopped.

The rider reported success on the right-shift check. The export shows right presses before and after the scheduled restart, with none during the five-second interruption. A right press during an actual interruption was logged on earlier rides. To verify the exact overlap, tap right **+** while the left says **Reconnecting** and note the displayed gear change.

1. Stop the diagnostic CLI before starting the app so both instances do not try to connect to the controllers. After the native build, run `.build/debug/clickbridge-app`.
2. Check that the **Right only** mode initially appears on a fresh install. Click **Start Bridge**, allow Bluetooth and local network access if prompted, wake the controller and pair ClickBridge in MyWhoosh. Verify that the device and network labels reflect readiness and connection.
3. Test **Test Up**, **Test Down**, **Disconnect Controllers**, and **Scan & Connect**. The controller controls should leave the MyWhoosh connection active. To change mode, stop the bridge first. In the scheduled restart mode, check the countdown and last reset request during a left restart.
4. Use **Export Log** and verify that the file contains only status and button events, with no controller identifiers or packet payloads. Stop the bridge from the menu bar, then quit the app.

## M6 — Packaged app first launch

**Passed on the test Mac.** The rider opened the packaged app from Finder and exported a log. The export shows MyWhoosh connecting and advertising capabilities, both controllers reaching Ready in scheduled left-restart mode, and three paired press/release events each for left − and right +. The rider reported that shifting worked. The export contains no scheduled restart.

Build the app with `scripts/build-macos.sh --zip`. Quit any existing ClickBridge instance, then double-click the generated `ClickBridge.app` in Finder. Expect the ClickBridge window and menu-bar item. Click **Start Bridge**, allow Bluetooth and local network access if prompted, wake the right controller, and pair ClickBridge under **OpenBikeControl** in MyWhoosh. Allow MyWhoosh local network access if prompted. Verify the app shows the controller as ready and one physical shift changes the displayed gear. Use **Stop Bridge** in the menu bar, then quit the app. Record any launch or permission problems and whether MyWhoosh paired.

## M6.2 — Remaining checks

The two hour-long trials and short controls session are complete. Use the following checks for remaining recovery and setup coverage. Record macOS and MyWhoosh versions, mode, outcomes and any recovery steps. Export the log before quitting. Only report observations you could check directly.

| Check | Action and expected result |
| --- | --- |
| Client reconnect | After the ride, quit MyWhoosh with ClickBridge running. Check for **Waiting for MyWhoosh**. Tap a button while disconnected, reopen MyWhoosh and reconnect. Expect no replay and one shift on the next deliberate tap. |
| Sleep and wake | With the bridge running and the ride ended, sleep the Mac, wake it, then wake the controllers. Check that they return to Ready, no phantom shift occurs and shifting works after reconnecting MyWhoosh. Note any manual steps. |
| Menu and preferences | Stop and start from the chain-link (+/−) menu, reopen the window, then quit from the menu. Relaunch and check the selected mode persisted and the bridge starts stopped. |
| Fresh setup | On a fresh tester account, follow the README. Check the right-only default, permission prompts, discovery and first shift. Record whether the controllers were previously paired or activated. |

Bluetooth off/on passed in the CLI. Sleep/wake has simulated coverage.

### Shift timing

The short test recorded 13 right **+** and 14 left **−** presses. All 27 had a matching release and a queued shift. The median processing time was 0.052 ms, with a range of 0.037–0.336 ms. The two on-screen test commands are excluded.

With MyWhoosh connected and controllers Ready, alternate several right **+** and left **−** or right **B** taps. Export the log promptly (150 entries retained). Look for entries such as `Right + press (report to queue 1.234 ms)`. The example value is illustrative. Only presses that queue a shift for at least one client get a timing. The CLI prints the same interval in seconds.

Timing begins just before decoding a Bluetooth report and ends after queuing the shift with Network.framework. It excludes controller and Bluetooth transit time, network delivery and MyWhoosh processing. It cannot establish physical button-to-message latency or confirm a gear change.

## Offline verification

The shared fixture tables can also run without an XCTest installation:

```sh
mkdir -p .build
swiftc -module-cache-path .build/module-cache -D CLICKBRIDGE_STANDALONE_TESTS \
  Sources/ClickBridgeCore/*.swift Tests/ClickBridgeCoreTests/*.swift \
  -o .build/clickbridge-tests
.build/clickbridge-tests
```

Expect seven advertisement cases, 13 notification cases, 24 session checks, 51 OpenBikeControl protocol checks, and the controller wire and power test to pass. With the diagnostic built, `python3 scripts/test-openbikecontrol.py` runs the TCP mock on IPv4 loopback. The diagnostic's `--help` path also runs without starting Bluetooth.
