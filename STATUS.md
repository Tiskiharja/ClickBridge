# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build remains pending.
- M1.1 and M1.2 implemented and checkpointed. Native debug build passed. All 33 standalone Bluetooth checks passed. Default `swift test` fails at XCBuild property-list initialization. Native `swift test` reaches test compilation and fails because Command Line Tools lacks XCTest.
- M1.3 physical evidence is in checkpoint `9a11935`. Both sides reached ready, reported paired inputs (including right B) and recovered after Bluetooth off/on. Dedicated right +, left −, and held-button checks remain open. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).
- M2.1 codec verified. The standalone harness passed 42 OpenBikeControl checks for records, split and coalesced input, malformed frames, and capability and button cleanup. Next connect the codec to Network.framework TCP and Bonjour.
