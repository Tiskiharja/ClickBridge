# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build remains pending.
- M1.1 and M1.2 implemented and checkpointed. All 33 standalone Bluetooth checks passed. M1.3 physical evidence is in `9a11935`. Both sides reached ready, reported paired inputs (including right B) and recovered after Bluetooth off/on. Dedicated right +, left −, and held-button checks remain open. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).
- M2.1 codec checkpoint `54f68fb` passed 42 protocol checks. The native debug build and loopback TCP mock passed. `dns-sd` browsed and resolved the Bonjour service, and a local TCP client connected through the advertised hostname and received a synthetic shift.
- Next checkpoint the TCP and Bonjour transport, then finalize the synthetic CLI and mock test. MyWhoosh pairing and the displayed gear check remain pending.
