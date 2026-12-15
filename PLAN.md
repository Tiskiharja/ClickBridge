# ClickBridge implementation plan

## Outcome
Build a free MIT-licensed native macOS bridge for both brand-new Zwift Click V2 controllers and MyWhoosh, using BLE controller input and the native OpenBikeControl network protocol. Target operation without a Zwift subscription, daily activation, or paid middleware via the known left-controller restart approach, **subject to verification on the user's actual firmware**. MyWhoosh retains exclusive smart trainer control. Compatibility evidence is recorded by milestone in [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).

## Upstream references
- TrainerHUD: https://github.com/hugoBourretDesmarais/TrainerHUD — reported MIT license; verify checked-out license and reuse relevant BLE discovery, Click V2 handshake, decoding, left restart, reconnection, and tests. Exclude FTMS/trainer/workout/HUD code.
- FreeBikeControl: https://github.com/grachpower/free-bike-control — reference for documented MyWhoosh workflow. Preliminary research did not establish a reuse license. Do not copy or translate its code without explicit suitable permission. If permission is obtained, reassess whether extending it is simpler.
- OpenBikeControl: https://github.com/OpenBikeControl/openbikecontrol-protocol — reported MIT license; verify URL, license, specification, examples, mDNS details, and protocol versions. Independently implement the network layer from licensed sources. Do not guess constants, framing or discovery records.

## Design
Click V2 left/right -> isolated CoreBluetooth sessions -> normalized button event router -> independent OpenBikeControl server (Network.framework TCP + Bonjour if required by spec) -> MyWhoosh virtual shifting -> trainer.

Swift Package Manager core plus diagnostic CLI and small SwiftUI app; macOS 14+ is a proposed target to verify, Apple Silicon primary, Intel where practical. Separate injectable Bluetooth transport, clock, parser, event router, and network sessions. Proposed directories: `Sources/ClickBridgeCore`, `Sources/ClickBridgeCLI`, `Sources/ClickBridgeApp`, `Tests`, `docs`, `scripts`. No admin privileges for normal use; no telemetry or cloud; no firmware updates or direct trainer control. Preserve MIT notices and record third-party provenance.

## M0 — Research and compatibility

Pinned upstream source evidence is in [docs/RESEARCH.md](docs/RESEARCH.md).

- [x] M0.1 Clone/inspect upstream in an ignored reference directory or outside repo. Pin exact SHAs; verify licenses. Document real source paths, functions, dependencies, packet formats, restart mechanism, build commands, upstream tests, and known firmware caveats in `docs/RESEARCH.md`. Verify actual upstream commands instead of assuming them.
- [x] M0.2 Build/run upstream TrainerHUD diagnostic path as applicable (headless self-test passed, full UI build unverified). Avoid connecting to trainer. Provide safe manual steps to check right and left inputs before/after restart without updating firmware. Record macOS and firmware if available; sanitize device identifiers. Hardware result stays pending until tested.
- [x] M0.3 Create minimal buildable Swift package and automated test harness, include LICENSE/third-party notices when appropriate. Record target and tooling requirements.

## M1 — Bluetooth subsystem
- [x] M1.1 Extract/adapt permitted TrainerHUD code; independently identify/discover/connect each side, handshake, subscribe, decode. Maintain per-controller states: disconnected, discovered, connecting, handshaking, awaiting input, ready, restarting, reconnecting, error. Ready requires a valid input notification. M4 owns the restart transition.
- [x] M1.2 Implement normalized events (side, physical button, press/release, monotonic timestamp). Use diagnostic CLI/logs; no trainer or network dependency. Mock transport and clock. Reuse licensed fixtures; test malformed/duplicate packets, simultaneous buttons, press/release, disconnect cleanup, side identity.
- [x] M1.3 Confirm upstream-equivalent packet decoding in tests and manual hardware diagnostics. Verify zero phantom inputs and zero trainer connections. Digital fixtures, physical input on both sides, right B, and Bluetooth power-cycle recovery passed. The M3 and M4 trials verified right +, held buttons, and left −. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).

## M2 — OpenBikeControl independently of BLE
- [x] M2.1 Read actual protocol spec and implement framing, parsing, capability negotiation, identity, button actions, TCP lifecycle and required Bonjour registration. Handle fragmented/coalesced TCP reads. Restrict exposure as far as discovery allows. No public internet forwarding.
- [x] M2.2 Provide synthetic up/down input via CLI or on-screen controls; create mock client and end-to-end message tests. Test invalid frames, unsupported actions, reconnect cleanup, press/release, disconnect.
- [x] M2.3 On actual Mac, use `dns-sd` with service type verified from spec. Confirm MyWhoosh discovers/connects and synthetic actions change displayed gear. Bonjour browse and resolve passed with `dns-sd`. MyWhoosh 6.3.0 stayed connected and registered synthetic shifts in both directions. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).

## M3 — Right-side integration
- [x] M3.1 Route verified physical right + to gear up, right B to down (confirm labels/packets); left minus to down later. Other buttons unassigned. One shift per deliberate press, no repeat initially, no stale replay after disconnect. Follow spec for action press/release. Routing and local wire tests pass. The physical right + and B mappings passed.
- [x] M3.2 Automated synthetic end-to-end test and real MyWhoosh right-hand shifting test. The simulated BLE-to-TCP test and physical shifts passed. The rider reported that MyWhoosh retained trainer control when the bridge stopped. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).

## M4 — Left-side restart and dual mode
- [x] M4.1 Adapt licensed upstream restart operation and timing (reported ~50 s, verify actual code). Distinguish controller reboot from host BLE disconnect. Use monotonic/injectable timer; cancel on shutdown/sleep/disconnect. Isolate right and network sessions from left restart. Re-handshake and re-subscribe; backoff on failures; clear pressed state and prevent reconnect phantom events.
- [x] M4.2 Add modes: both with scheduled restart (opt-in), both with manual prior activation, right only by default. No automatic Zwift login. Test mock timing, cancellation, failure recovery, held buttons, concurrent connection attempts, sleep/wake.
- [ ] M4.3 Validate both sides with actual hardware over 60 min: left restart auto-recovers, right and MyWhoosh stay connected, no spurious shifts, no daily activation in restart mode. Measure downtime and latency; proposed targets ~2 s restart interruption and <100 ms normal button-to-message (not guaranteed). If firmware is incompatible, document evidence and provide right-only fallback and record the right-only result. The 60-minute ride passed with occasional first-tap misses on left −. The ride log recorded 66 completed left re-handshakes and no right BLE or OpenBikeControl disconnect. The rider confirmed neither controller had been activated through Zwift. The short hardware trial measured a median of 0.052 ms from report decoding through network enqueue across 27 presses. Physical button-to-message latency remains unverified. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).

## M5 — Minimal UI and diagnostics
- [ ] M5.1 SwiftUI compact window/menu bar: Bluetooth and per-side readiness, MyWhoosh status, mode, last button/restart, countdown and bounded diagnostic log. Start/stop, scan, connect/disconnect, gear tests, reset, log export. Persist options with UserDefaults. Do not display unconfirmed actual gear. A right-only 60-minute app ride, a dual-controller app session in left restart mode, and log export passed by rider report. App model tests cover controls, mode persistence and restart deadlines. The short trial covered the test shifts, controller controls and countdown. Verify menu actions and mode persistence across relaunch.
- [ ] M5.2 Structured sanitized logs, optional raw hex, permission descriptions, backoff and cleanup. Handle Bluetooth off/on, network reconnect, sleep/wake, and shutdown. Tests for duplicates and stale events. Bounded logs, permissions, retry handling and cleanup are implemented. Repeated sleep/wake and client recovery passed simulation. Optional raw hex is absent. Verify real sleep/wake, client reconnection and menu shutdown using the M6.2 checklist.

## M6 — Packaging and release
- [x] M6.1 Reproducible `swift build -c release`, `swift test`, `scripts/build-macos.sh` with standard .app and optional ZIP, Info.plist usage descriptions, relevant entitlements, local ad-hoc signing. Document any missing notarization; never disable OS protections. Add installation/troubleshooting and third-party notices. Local bundle and ZIP verification, Finder launch, and MyWhoosh pairing with both controllers passed.
- [ ] M6.2 Complete manual matrix in `docs/HARDWARE_TESTING.md`: brand-new pairing, right + and B, left minus, repeated restarts, right shift during left restart, held button, network disconnect/reconnect, Bluetooth off/on, sleep/wake, 60-minute ride, MyWhoosh-only resistance. Record commands, observed evidence, limitations and measurements. Do not claim completion unless all required actual-hardware gates pass.

- [ ] M6.3 GitHub Actions (added by request). Build and test on Apple Silicon for pull requests and pushes to master. Verify local packaging, publish a versioned ZIP and SHA-256 checksum only on matching version tags, and show status badges in the README. Verify hosted CI and the first release separately.

## Execution policy
M0.2 and M1.3/M2.3/M3.2/M4.3/M6.2 may require a human at the Mac; work on independent testable tasks while those are pending. Do not treat unverified dependencies as proven. Keep STATUS.md updated and use Git checkpoints. Finish the current small task and checkpoint before expanding scope. If hardware is unavailable, stop at a reproducible build and precise test instructions with remaining gates explicitly pending.

## Out of scope
Direct FTMS, custom gearing physics, workouts/sensors/HUD, account automation, firmware flashing, mobile/Windows/Linux, cloud/telemetry, paid tiers, auto-updates, other controllers.
