# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build and physical checks remain pending. See [RESEARCH.md](docs/RESEARCH.md).
- Recovered package checkpoint `ac03e18` verified Git staging and commit writes. Decoder checkpoint `042c425` passed seven advertisement and 13 notification cases.
- M1.1/M1.2 partial. The standalone harness now also passes 13 fake-clock session checks for input readiness, handshake retries, duplicate notifications, simultaneous buttons, side isolation, cleanup and held buttons at reconnection. Native SwiftPM compiles the core, but Command Line Tools lack XCTest.
- Next connect the session to CoreBluetooth and expose per-side state and event diagnostics through a CLI.
