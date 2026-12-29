# Contributing to Orbit

Orbit is a privacy tool. Correctness, honest reporting, and keeping existing
vaults readable matter more than speed. Most contributors are coding agents.
This file is a runbook with steps and checkable done states. Read
[`docs/AGENT_GUIDE.md`](docs/AGENT_GUIDE.md) next for architecture, subsystem
maps, task recipes, and debugging steps.

## Start here

1. Read [`docs/LOCAL_SETUP.md`](docs/LOCAL_SETUP.md) to get Orbit running
   locally (prerequisites, host test libraries, local-vault dev mode, and
   troubleshooting).
2. Read this file fully, then [`AGENTS.md`](AGENTS.md) for the hard invariants.
3. Read [`docs/AGENT_GUIDE.md`](docs/AGENT_GUIDE.md) before editing.
4. Open an issue first for anything larger than a small fix. Design decisions
   get an ADR in `docs/adr/`.
5. Work on a branch. `main` accepts pull requests only.
6. Run the verification commands below. Green means exit 0 and the stated
   output.
7. Open the pull request with the template filled in.

Done state for a change: format clean, `flutter analyze` clean, full relevant
tests green, and PR checks green.

## Toolchain and setup

For full copy-paste setup instructions (including Ubuntu/Debian host libraries,
`--dart-define=ORBIT_E2E=1` local-vault testing without Telegram keys, building
gitignored `libtdjson.so`, and troubleshooting), see
**[`docs/LOCAL_SETUP.md`](docs/LOCAL_SETUP.md)**.

Summary:

- Flutter is pinned in CI (`.github/workflows/ci.yml`), currently **Flutter
  3.24.5** and **Dart 3.5.4**. `flutter` and `dart` must be on `PATH` (for
  example, `$HOME/flutter-sdk/bin`).
- Host tests need **`libsodium`** (`libsodium23` and `libsodium-dev` on
  Debian/Ubuntu). Encrypted database tests need host **SQLCipher**; build it
  using the command in [`docs/LOCAL_SETUP.md`](docs/LOCAL_SETUP.md#3-set-up-host-libraries-for-full-tests)
  or point at it with `ORBIT_SQLCIPHER_LIB` (see `app/test/sqlcipher_host.dart`).
  When host SQLCipher is missing, database tests skip silently — a skipped
  database test is not proof.
- Android builds need **Java 17**, **Android SDK** (`compileSdk 35`, `minSdk
  26`), **NDK `27.1.12297006`**, **CMake `3.22.1`**, and a **64-bit**
  (`arm64-v8a` or `x86_64`) Android 8.0+ emulator or device.

## Verification commands

Run app commands from `app/`:

```bash
flutter pub get
find lib test -name '*.dart' -not -path 'lib/l10n/gen/*' -print0 \
  | xargs -0 dart format --output=none --set-exit-if-changed
flutter analyze
flutter test --concurrency=1
flutter build apk --debug
```

Run recovery CLI commands from `tool/orbit_cli/` when the CLI is touched:

```bash
dart pub get
dart format --output=none --set-exit-if-changed bin test
dart analyze
dart test
```

End-to-end tests need a booted emulator with `sample.mp4` in `Download/`:

```bash
cd app
flutter build apk --debug --dart-define=ORBIT_E2E=1
cd e2e
npm install
npm test
```

Golden refresh:

```bash
cd app
flutter test --update-goldens test/responsive_layout_test.dart
```

Open the refreshed `app/test/goldens/design_gallery_light.png` and check the
diff before keeping it.

## Repo map

| Path | What lives there | Reach for it when |
| --- | --- | --- |
| `app/lib/main.dart`, `app_shell.dart` | Provider graph, bootstrap, tab shell, bottom navigation, update banner | Startup, navigation, shared providers |
| `app/lib/ui/` | Theme, tokens, shared widgets, `orbit_feedback.dart`, `masonry_grid.dart` | Any visual or interaction change. Read `docs/DESIGN_SYSTEM.md` first. |
| `app/lib/library/` | Home screen, category and recent pages, selection, move and copy, search, trash, tags, storage, rewind | Browsing, grid layout, file actions |
| `app/lib/viewer/` | Media, PDF, document, OCR viewers, `legacy_office.dart` | Preview or playback work |
| `app/lib/vault/` | `VaultService`, `VaultEnvironment`, crypto-facing storage, thumbnails, metadata sync, restore, parity | Storage, restore, thumbnails, playback source. Highest care. |
| `app/lib/db/` | Drift and SQLCipher schema, migrations, generated `database.g.dart` | Schema or query work |
| `app/lib/telegram_gateway/` and `app/android/.../kotlin/` | TDLib gateway, auth, transport, Android bridges and services | Telegram or native-channel work |
| `app/lib/transfers/` | Persistent transfer queue, foreground service, transfer UI | Import, resume, pause, and cancel work |
| `app/lib/onboarding/` | Welcome, restore, Telegram sign-in, onboarding theme | Anything before first unlock |
| `app/lib/security/` | App lock, device credential prompt, lock screen | Access control |
| `app/lib/updates/` | GitHub release checks and in-app installer sheet | Update flow |
| `app/lib/l10n/` | `app_en.arb` (source), `app_es.arb`, `app_hi.arb`, `gen/` (generated) | New UI strings. Edit all three ARBs, then run `flutter gen-l10n` in `app/`. |
| `app/test/` | Unit, widget, migration, and golden tests (`ui_harness.dart`, `bootstrap_harness.dart`) | Every behavior change lands a test here |
| `app/e2e/` | Android end-to-end suite | Release or UI flow smoke checks |
| `tool/orbit_cli/` | Offline recovery CLI | Phrase-to-export tooling |
| `docs/` | Agent guide, design system, UX research, release process, data format, ADRs, static site | Design, decisions, release, format, public pages |

Dependency direction points inward: UI calls vault and use-case code, and use
cases call crypto and gateways. UI never imports gateways or crypto directly
when a use case exists.

## Layering and data shape

- `OrbitDatabase` is the local UI source of truth. Network and Telegram work
  reconcile in the background. Browsing never waits on a spinner for the
  network.
- `VaultService` owns file use cases over the database and gateway. Screens
  read providers from `main.dart` or their feature file.
- Local index rows are a cache of encrypted durable state in the metadata log
  and content parts.
- Media playback uses a loopback range server and decrypts only overlapping
  blocks. Do not load whole media files to preview them.

## Invariants (break means reject)

- Existing vaults stay readable. No format change lands without a migration
  path and a test vector. Schema version bumps require migration tests for each
  step.
- The local database is the UI source of truth. Network work is background
  reconciliation, and browsing never waits on a spinner for the network.
- Errors say what happened, what the app is doing, and one next action. Empty
  states explain the next action instead of showing blank space.
- Widget `Key`s and semantics labels are contracts with tests and e2e. Rename
  them only with their tests in the same PR.
- Destructive actions confirm first with `OrbitConfirmDialog`. Actions that
  wait show a busy state with `OrbitBusyButton` or equivalent and ignore double
  taps.
- Toasts go through `OrbitToast` so position stays fixed above bottom bars and
  media controls.
- Every non-folder file row shows a thumbnail when one can be generated with
  `FileTile` or `ThumbnailImage`. Swipe image galleries stay image-only.
- New strings land in English, Spanish, and Hindi together, then
  `flutter gen-l10n`. Commit generated files in `lib/l10n/gen/`, which the
  format gate excludes.
- No analytics, telemetry, or hosted backend without an explicit ADR. No
  secrets, keystores, API hashes, `app/android/key.properties`, or plaintext
  data in git. Android backup stays off.
- Migration and helper `.mjs` scripts stay local. Do not commit them.
- Use design tokens and shared components in `app/lib/ui/`. Do not add literal
  hex colors, a second snackbar helper, or a new dialog style in a screen.
- Preserve accessibility: 48 dp targets where applicable, semantic labels on
  icons and controls, 200 percent text support, and reduced motion support.

## Task recipes

| Task | Steps |
| --- | --- |
| Add or change a string | Add the key to `app_en.arb`, `app_es.arb`, and `app_hi.arb`. Run `flutter gen-l10n` in `app/`. Use `context.l10n.<key>`. Update `l10n_test.dart` when placeholders change. |
| Change schema | Update `app/lib/db/database.dart`, bump `schemaVersion`, regenerate `database.g.dart` with `dart run build_runner build --delete-conflicting-outputs`, add migration tests, update `docs/DATA_FORMAT.md`. |
| Change crypto or format | Read `docs/DATA_FORMAT.md`, `SECURITY.md`, `THREAT_MODEL.md`, and the relevant ADR. Add a migration and a test vector. Keep native and Dart ciphers compatible. |
| Change home or grid | Read `docs/DESIGN_SYSTEM.md`. Keep natural aspect ratios and shortest-column packing in `OrbitMasonrySliver`. Check light, dark, narrow widths, and 200 percent text. |
| Change playback or restore | Read the streaming and restore sections of `docs/AGENT_GUIDE.md`. Add scripted TDLib or media stream tests. Check real-device limits in the release notes. |
| Change viewer or preview | Add widget tests with fake players or services. Check loading, error, retry, and back behavior. |
| Update screenshots or site | Build the app, capture 1080x2400 screenshots from the running build into `docs/img/`, update `README.md`, `docs/index.html`, and `STATUS.md` together. |
| Prepare a release | Follow `docs/RELEASE.md` in order. Update version, release notes, README, site, and status. Run the full checks and build the signed APK before tagging. |

Full task recipes with file lists live in
[`docs/AGENT_GUIDE.md`](docs/AGENT_GUIDE.md#task-recipes).

## Test map and traps

- Run `flutter test --concurrency=1`. Several widget tests flake in parallel.
- Tests that touch files, isolates, or real async work inside `testWidgets`
  need `tester.runAsync(...)` so they do not stall on the fake clock.
- Changing a shared helper changes every caller. Grep all callers before
  editing, then fix the root cause once in shared code.
- A widget below the fold is still in the tree but does not hit test. Scroll or
  call `ensureVisible` before tapping. Do not weaken the assertion.
- `gen-l10n` output drifts when ARB files differ. Regenerate and commit `gen/`
  in the same PR.
- Release builds fail in Gradle without a complete
  `app/android/key.properties`. Debug builds work without it. Never add a
  debug-key fallback.
- Host SQLCipher missing makes database tests skip. Check skipped counts in
  test output.
- Media3 playback and Android bridges are faked in widget tests. Only the
  Android e2e suite or a real device exercises the native path.
- Live Telegram proof covers single-part upload and read-back. Multi-GB
  uploads, process-kill resume, FloodWait, second-device restore, and restored
  remote video still need device verification.

The full test map is in
[`docs/AGENT_GUIDE.md`](docs/AGENT_GUIDE.md#testing-map).

## How changes ship

1. Branch, change, verify with the commands above.
2. Open a pull request using `.github/PULL_REQUEST_TEMPLATE.md`: problem,
   approach, verification output, screenshots for UI, risk, and rollback note.
   CODEOWNERS requests review automatically.
3. CI gates merge: format check, `flutter analyze`, full suite, debug APK, CLI
   tests, CodeQL, and secret scan. `main` requires the `test` and `cli` checks
   green.
4. Maintainers only: bump `version:` in `app/pubspec.yaml`, add
   `docs/RELEASE_NOTES_<version>.md`, update size and version lines in
   `README.md`, `docs/index.html`, and `STATUS.md`, run the pre-live checklist
   in `docs/RELEASE.md`, then tag `v<version>`. The release workflow signs,
   verifies, and publishes.

## Reporting security issues

Do not open a public issue for a vulnerability. Follow [`SECURITY.md`](SECURITY.md).

By contributing you agree that your work is licensed under the MIT license.
