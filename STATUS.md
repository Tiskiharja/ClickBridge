# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build and physical checks remain pending. See [RESEARCH.md](docs/RESEARCH.md).
- M0.3 and M1.1 identification checkpoint. The macOS 14 Swift package built using native SwiftPM with the module cache under .build. All seven manufacturer-data fixtures passed through the standalone harness. Default SwiftPM previously failed to initialize XCBuild, and the local Command Line Tools lack XCTest.
- Git staging succeeded after the permissions update. Next for M1.1, implement the controller notification decoder and check it against the pinned fixtures before adding the handshake and transport.
