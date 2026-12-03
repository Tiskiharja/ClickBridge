# Agent instructions

## Start or resume
- Read PLAN.md, STATUS.md, and DECISIONS.md before making changes. These files are the durable project context, not the chat transcript.
- Inspect `git status --short`, `git log -5 --oneline`, and relevant diffs. Preserve user changes and reconcile interrupted work with STATUS.md before choosing the next task.
- Follow PLAN.md in dependency order. Work on small independently verifiable tasks; continue to the next unblocked task within the requested scope without asking for routine decisions.
- Do not claim completion until the applicable acceptance checks have evidence. Distinguish automated, simulated and real-hardware verification.

## Engineering rules
- Native Swift, CoreBluetooth, Network.framework, SwiftUI; minimal dependencies. MyWhoosh alone controls the trainer. No firmware updates, paid services, Zwift login automation, direct resistance control or keyboard emulation for MVP.
- Verify upstream licenses and exact commit SHAs before reuse. Preserve notices. No copying unlicensed FreeBikeControl code; use the licensed public protocol specification instead. Do not invent protocol constants or hardware behavior.
- Make changes within the repository; request permission for external or destructive operations, signing credentials, or installing system software. Never discard unknown changes, rewrite history, or push without instruction.
- Run relevant tests after changes and full `swift test` when possible. Keep diagnostics free of secrets; do not commit personal device identifiers, captures containing secrets, or build outputs.

## Checkpoints and interruptions
- Before each task, write the task ID, status and intended next action in STATUS.md. After each meaningful test, finding, or code slice, update STATUS.md with actual evidence, remaining work, and the next command/action. Keep it short and current.
- Record significant choices, failed approaches and reasons in DECISIONS.md. Update PLAN.md checkboxes only when corresponding acceptance criteria are met; record any scope changes explicitly.
- Commit coherent, reviewed project changes at each tested checkpoint, including updated Markdown state. Stage only intended files; do not commit unrelated user changes. If a partial task cannot be safely committed, leave it intact and describe its state.
- Never wait until the end of a long session to checkpoint. When stopping or approaching a known limit, save state first. A sudden interruption may prevent a final checkpoint; the next agent must reconcile status with Git and actual files.
- Stop for genuine hardware/permission blockers if no independent task can proceed. Provide exact user actions, commands, and expected output, then document the blocker. Do not repeatedly retry the same failing operation without new evidence.
