# Dual N-Back

Read `AGENTS.private.md` next to this file if it exists.

## Layout

- `DualNBackCore`: shared game logic, models, storage and bundled speech. Tests in `DualNBackCore/Tests/DualNBackCoreTests`.
- `DualNBackiOS`: the iPhone app. `SwiftDualNBackPrototype`: the macOS app (no longer distributed).
- Keep shared behavior in `DualNBackCore`; platform UI in its app target.

## Checks

- Linux: `./scripts/check.sh` runs the security scan, parses every Swift file and runs the score-history tests. It needs Swift 6.3.2 (dev-handbook `ios/docs/linux-swift.md`).
- Mac (full suite, including the game engine and speech timing): `swift test --package-path DualNBackCore`.
- Changes to bundled speech should also check resource availability and timing calibration.
- UI changes: PRs include before/after screenshots when one can be taken.

## Style

Four-space Swift indentation; match the surrounding code (no formatter configured). Test classes end in `Tests`, methods start with `test`. Commit subjects are short and imperative (`Add ...`, `Fix ...`).

## Security

No credentials, signing keys or machine-specific paths in Git. Release signing material lives in GitHub Actions secrets (`docs/RELEASE_SIGNING_SETUP.md`).

## Shared iOS process

At the start of every task read dev-handbook `ios/START.md`. Adopted process revision: not recorded yet (the guide is at 2026-11-29.1); tell the owner which changes aren't adopted, and record the revision here once they are. This app has no TestFlight pipeline yet.

## App Studio

App ID: `dual-n-back`. List notes with `~/Projects/app-studio/tools/app-studio feedback list --app dual-n-back` (Linux machine only; the Mac copy is out of date).
