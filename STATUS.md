# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build and physical checks remain pending. See [RESEARCH.md](docs/RESEARCH.md).
- Recovered package and advertisement checkpoint at `ac03e18`. Git staging and commit writes succeeded. The macOS 14 package built with native SwiftPM.
- M1.1 partial. The standalone harness passed seven advertisement and 13 notification cases, including TrainerHUD digital vectors and malformed frames. Native `swift test` compiled the core and stopped at missing XCTest in Command Line Tools.
- Next implement the per-side handshake and event lifecycle with a fake transport and clock, then attach CoreBluetooth and expose the diagnostic CLI.
