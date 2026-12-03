# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build and physical checks remain pending. See [RESEARCH.md](docs/RESEARCH.md).
- Recovered package checkpoint `ac03e18` verified Git staging and commit writes. Decoder checkpoint `042c425` and session checkpoint `795dd94` preserve the tested M1 slices.
- M1.1 and M1.2 implemented. Native debug build and `clickbridge-diagnostic --help` passed. Verified the embedded Bluetooth usage description with `otool` and `plutil`. The standalone harness passed seven advertisement cases, 13 digital notification cases and 13 fake-clock session checks. Default `swift test` fails at XCBuild property-list initialization. Native `swift test` reaches test compilation and fails because Command Line Tools lacks XCTest.
- M1.3 physical verification pending. Next run `.build/debug/clickbridge-diagnostic` with both controllers and record readiness, presses, releases and reconnect behavior using [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md). M4 owns left restart and activation modes.
