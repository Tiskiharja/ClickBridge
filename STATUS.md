# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build remains pending.
- M1.1 and M1.2 implemented and checkpointed. M1.3 physical evidence is in `9a11935`. Both sides reached ready, reported paired inputs (including right B) and recovered after Bluetooth off/on. Dedicated right +, left −, and held-button checks remain open.
- M2.1 and M2.2 implemented. Codec checkpoint `54f68fb` and transport checkpoint `e93c23f` preserve the verified slices. Native debug build passed. All 75 standalone checks and the loopback TCP mock passed. `dns-sd` browsed and resolved the service, and a local TCP client connected through the advertised hostname and received a synthetic shift. Native `swift test` still fails at missing XCTest in Command Line Tools.
- M2.3 pending MyWhoosh confirmation. Run `.build/debug/clickbridge-diagnostic --openbikecontrol` on the MyWhoosh Mac, pair ClickBridge, and record the displayed gear before and after each of `up` and `down`. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).
