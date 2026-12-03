# Current status

- M0.1 complete. Inspected clean sibling checkouts, pinned all three revisions, verified licenses and documented actual controller and TCP implementation paths in [RESEARCH.md](docs/RESEARCH.md).
- M0.2 automated diagnostic complete. A standalone `swiftc` build of TrainerHUD's unchanged SelfTest and parser sources passed all 24 checks (`ALL PASSED`, exit 0). The full upstream UI build remains unverified. Default SwiftPM failed to initialize and its native backend reached a missing SwiftUIMacros plugin. See the research notes for the tested command and manual procedure.
- OpenBikeControl example codec tests passed. Discovery and BLE cases required unavailable optional Python dependencies (zeroconf and bless).
- Hardware checks pending. The manual procedure keeps the trainer powered off and firmware unchanged.
- Last Git checkpoint none. The repository has an empty history. `git add` still failed creating `.git/index.lock` with `Operation not permitted`. Research and progress are saved in workspace files.

- Next task M0.3. First save the reviewed M0.1–M0.2 Git checkpoint once Git metadata is writable. Then build and test the minimal Swift package. The controller-only physical trial can run independently.
