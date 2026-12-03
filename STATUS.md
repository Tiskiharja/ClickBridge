# Current status

- M0.1–M0.3 acceptance is reflected in PLAN.md. The pinned TrainerHUD headless self-test passed all 24 checks. The upstream UI build remains pending.
- M1.1 and M1.2 implemented and checkpointed. M1.3 physical evidence is in `9a11935`. Both sides reached ready, reported paired inputs (including right B) and recovered after Bluetooth off/on. The M3 trial verified right + and hold. Dedicated left − remains open.
- M2.1 and M2.2 implemented. Codec checkpoint `54f68fb` and transport checkpoint `e93c23f` preserve the verified slices. Native debug build passed. All 80 standalone checks and the loopback TCP mock passed. `dns-sd` browsed and resolved the service, and a local TCP client connected through the advertised hostname and received a synthetic shift. Native `swift test` still fails at missing XCTest in Command Line Tools.
- M2.3 verified on MyWhoosh 6.3.0. The diagnostic stayed connected until Control-C and the user confirmed both synthetic shift directions registered. See [HARDWARE_TESTING.md](docs/HARDWARE_TESTING.md).
- M3 physical shifting verified. Right + and B moved the gear one step per press, a hold shifted once, and A had no gear effect. Right BLE reconnected after a brief interruption with the OpenBikeControl session still connected. The trainer-control observation remains open.
- M4.1 scheduled reset and watchdog passed 22 standalone session checks, including left-only timing, disconnect cancellation, held input and right-side isolation. Physical reset behavior remains pending.
- Next M4.2, expose opt-in restart and manual prior activation modes, route left minus, and wire system sleep/wake cancellation without stopping the network listener.
