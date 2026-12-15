# Decision log

## D001 — Minimal native bridge (proposed)
Use Swift with separate BLE input and OpenBikeControl network layers; MyWhoosh owns trainer resistance. This avoids combining two full apps. Validate against current upstream documentation before finalizing.

## D002 — Licensing boundary (proposed)
Reuse TrainerHUD code only after verifying the license at the pinned revision; implement network behavior from licensed protocol sources. FreeBikeControl's reuse permission is not established, so do not copy code. Keep attribution and notices.

## D003 — Restart strategy (proposed)
Investigate the upstream left-side restart workaround; do not assume compatibility on brand-new hardware. Keep right-only fallback. No Zwift login automation or firmware modifications for MVP.

## D004 — Recovery design
Use AGENTS.md as workflow rules, PLAN.md as acceptance criteria, STATUS.md as durable checkpoint, and this file for rationale. Git and actual evidence prevail over stale notes. Record new decisions with rationale, alternatives and validation.

## D005 — Branch research and source provenance

The browser exposed both MIT license files, TrainerHUD's dependency-free manifest and build scripts, and the OpenBikeControl network specification. Local GitHub resolution failed, and the browser did not provide verified commit SHAs or the TrainerHUD BLE implementation. Keep the research as preliminary evidence. Implementation depends on inspecting pinned source.

## D006 — Verify network record boundaries

The mDNS specification's button-state record has variable length without a count field. Verify the pinned TCP examples and MyWhoosh behavior before committing to an output format. TCP read boundaries do not preserve message boundaries.

## D007 — Pinned sibling sources and session behavior

Verified clean sibling checkouts and license files at the revisions in the research notes. TrainerHUD confirms the left reset byte and 50-second schedule, and documents right-side relay through the left controller in source. Use independent sides, validate input before marking a session ready, and keep the reset timer and reconnect handling local to the left session. The pinned OpenBikeControl mock emits single-pair button records. Its trainer examples rely on TCP read sizes, so treat them as illustrative and verify MyWhoosh separately.

## D008 — Run upstream parser self-test headlessly

The exact TrainerHUD SwiftPM app build failed in this Command Line Tools environment. Native SwiftPM exposed a missing SwiftUIMacros plugin in the UI files. A temporary entry point invoking the unchanged SelfTest and parser sources exercises the upstream fixtures without starting Bluetooth or changing the checkout.

## D009 — Swift package and fixture harness

Use Swift tools 5.9, a macOS 14 deployment target, a dependency-free core library and XCTest. The first core type uses the pinned TrainerHUD manufacturer and product bytes. Its tests use short synthetic advertisements covering each side, unknown vendors and products, truncated data and a nonzero data slice offset.

The local Command Line Tools compile the library but lack XCTest. Keep the XCTest target for full Xcode and run its shared fixture table locally through a standalone entry point.

## D010 — Validate complete digital notifications

Use the pinned TrainerHUD digital masks for Click V2. The bridge requires an explicit 32-bit bitmap and validates the whole top-level protobuf envelope before accepting it. It skips unrelated fields, including the Ride analog payloads, and rejects truncated or overflowing data so a damaged notification cannot synthesize a press or release.

## D011 — Session readiness and button baseline

A Click V2 link subscribes to both notification characteristics before sending RideOn. It stays in awaiting-input after the acknowledgement until it receives a valid digital report. The initial report establishes the held-button baseline, so a held button across a reconnect cannot cause a press. If the controller sends its first report on a button press, that press establishes the baseline and the next press is eligible. Emit releases only for previously reported presses and clear them on every teardown. Filter the shared digital bitmap by the physical side so a left-side relay never creates a duplicate right event. Report encrypted RideOn replies and lost-control messages as connection errors.

## D012 — Scope Bluetooth discovery and retries per side

Scan the two service advertisements from pinned TrainerHUD and establish a link only when Click V2 manufacturer data identifies a side. Keep separate characteristic discovery, timers and sessions for each peripheral. Use a 20-second local setup timeout and retry ordinary disconnections after one to eight seconds with backoff. Stop automatic retries after loss of control or an encrypted handshake until the diagnostic is restarted or Bluetooth is cycled. The diagnostic embeds the macOS Bluetooth usage description and prints only availability, side, state and normalized events.

## D013 — OpenBikeControl TCP record boundaries

Implement the MIT-licensed OpenBikeControl specification at `2cfc96d95d0c9e3e893963652176728504d81d4b`. Emit a single ID/state pair per button record, as its TCP mock does. This preserves the published wire format. A client reading multiple pairs cannot infer general message boundaries without additional framing, so verify acceptance with MyWhoosh. The bridge only receives app-info and haptic messages. Decode their bounded lengths across reads, and close on an unknown type or an invalid frame because the stream has no resynchronization marker. Negotiate clicks per client. An absent capability list or an empty list allows both shift actions.

## D014 — Bonjour discovery with same-Mac TCP sessions

Advertise the ClickBridge service through Network.framework on the local Bonjour domain. Accept a TCP peer only on a loopback path or when the connection's local and remote addresses match. The loopback diagnostic instead binds to IPv4 loopback and skips Bonjour. Limit concurrent connections and pending writes, discard capability and pressed state at disconnect, and send an initial status plus periodic status every 45 seconds. The production diagnostic stores a random installation ID for a stable TXT identity. Local smoke tests exercise exact bytes and capability behavior without printing device IDs or endpoints.

## D015 — Diagnose the MyWhoosh reconnect loop

MyWhoosh reached the TCP listener and sent capabilities, followed by a parser rejection on every attempt. The original CLI collapsed every parser failure into the same message. Report the reason and the type and stream offset when available. Preserve frame validation until the actual rejected input is known. Log structural metadata only.

## D016 — Tolerate the observed zero byte after MyWhoosh app-info

The second MyWhoosh trial reported `0x00` at stream offset 32 after capabilities. The pinned app-to-device format specifies no message starting with that byte. As a compatibility trial, consume it as a no-op at a record boundary after valid app-info. Keep all other framing checks in effect. The local mock confirmed shift delivery after the byte. Its meaning and MyWhoosh gear behavior remain unverified.

## D017 — Handle a leading zero as well as a post-capability zero

The next MyWhoosh trial sent `0x00` as the first byte on a new connection. Remove the app-info prerequisite from the boundary check in D016. The loopback test now verifies negotiation and shifting when zeros arrive on both sides of app-info. Unexpected message types still close the connection.

## D018 — Route right-controller edges through the verified network service

The bridge mode connects to the right Click V2 and routes right + and B press and release edges to Shift Up and Shift Down. The Bluetooth session handles duplicates, held-button baselines and teardown releases. The OpenBikeControl peer sends edges only to currently connected clients that support them and discards per-client press state on network disconnect. Keep synthetic network testing available independently. The simulated wire test exercises the same router and TCP listener as the bridge.

## D019 — Schedule the pinned left reset and observe the resulting BLE drop

Use the left reset byte and 50-second post-handshake delay from pinned TrainerHUD. Clear reported input and wait in restarting for the peripheral disconnect. A five-second local watchdog reports restart timeout before the transport falls back to cancelling the host BLE link. Right-side sessions and network peers remain independent. Successful re-handshake starts a fresh timer. Disconnect and shutdown cancel the old timer.

## D020 — Keep experimental left modes explicit

Keep the verified right-only bridge as the default. Scheduled left restart and manual prior activation each require a CLI flag. The manual mode writes TrainerHUD's pinned command after the left handshake. macOS workspace sleep and wake notifications stop and rebuild Bluetooth sessions while leaving the TCP listener running. When right B and left minus overlap, each client tracks both sources and releases the shared Shift Down state only after the remaining source releases.

## D021 — Build the control window with the Command Line Tools

The current SDK's SwiftUI `@State` macro requires the SwiftUIMacros plug-in missing from Command Line Tools. Keep transient export state in the existing Combine model and bind the SwiftUI exporter to it. Both the app and diagnostic use the package's embedded permission descriptions. The app uses the production Bluetooth and OpenBikeControl sessions and keeps right-only mode as the first-run selection.

## D022 — Retain the reconnect button baseline

The 60-minute trial was usable with occasional missed first taps on left −. This fits the existing first-report baseline, which prevents a held button from generating a gear change after a reconnect. The rider accepted the behavior, so keep the baseline and document it in the quick start.

## D023 — Group repeated discovery timeouts in the app log

The rider confirmed that all 75 timeout/reconnect pairs in the export occurred after the right-only ride, while the app was open during cleanup. The retries filled the 150-entry history. Group consecutive discovery timeouts by controller, keeping the initial timestamp, retry count and latest occurrence. A different controller state ends the group, except for the automatic reconnect state between retries. Test that an earlier readiness event survives the same 75 retries.

## D024 — Package local test builds as standard macOS apps

Use the SwiftPM release executable and the app’s existing permission metadata to assemble a Finder-launchable bundle for the build Mac’s architecture. Include the license and third-party notices in the sealed resources. Ad-hoc signing supplies a local signature without signing credentials. Each build goes into a fresh directory, with an optional ZIP. A distributed, notarized release is a separate step.

## D025 — Check builds on macOS and publish only new version tags

Use the same check script locally and on the GitHub-hosted Apple Silicon runner. Keep source checkout and builds read-only. Only the separate release job receives repository write access. It downloads the verified ZIP and checksum without checking out or running project code. Require the tag to match the app version and use GitHub’s built-in token. Developer ID signing and notarization are deferred. The workflow pins GitHub’s MIT-licensed checkout, upload-artifact and download-artifact actions to verified commit SHAs.
