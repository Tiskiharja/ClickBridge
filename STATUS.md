# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build remains pending. See [RESEARCH.md](docs/RESEARCH.md).
- M1.1 and M1.2 implemented and checkpointed. Native debug build passed. All 33 standalone Bluetooth checks passed. Default `swift test` fails at XCBuild property-list initialization. Native `swift test` reaches test compilation and fails because Command Line Tools lacks XCTest.
- M1.3 hardware evidence recorded. Both sides reached ready, reported paired button events (including right B) and recovered after a Bluetooth off/on cycle. Dedicated right +, left −, and held-button checks remain open. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).
- Next M2.1, with no BLE dependency. Recheck the pinned OpenBikeControl MIT license and implement bounded streaming decoding and the device records before attaching TCP and Bonjour.
