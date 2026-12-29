# Orbit 0.33.3

Orbit 0.33.3 restores the stable 0.32.0 app behavior in a replacement release:
official builds bundle Orbit's Telegram API credentials again, so sign-in goes
straight to phone number and code with no API ID or hash fields. Vaults created
or updated by 0.33.0-0.33.2 stay readable in place.

## What changed

- **Bundled Telegram sign-in restored:** Official builds use Orbit's bundled
  Telegram API credentials, so **Sign in with Telegram** asks only for your
  phone number and code. The 0.33 guided personal API key screens and the
  manual API ID/hash step are gone from the official build flow (source builds
  without the defines still keep the manual step).
- **Stable 0.32.0 interface and upload layout:** Home, Folders, the Welcome
  carousel, viewer controls, transfer behavior, and 4 MiB part imports match
  0.32.0. New imports use the proven 4 MiB part geometry and 16 MiB bundle cap
  again.
- **0.33 vaults stay readable:** Database schema version 7 opens existing
  0.33.2 vaults in place, including the added category and job columns and
  indexes. Snapshots decode gzip single-chunk and chunked payloads, metadata
  logs read batched operations, the local gateway replays its WAL, and the
  thumbnail cache reads the sharded layout.
- **0.33 files and pending uploads keep working:** 32 MiB parts, 32 MiB
  bundles, and mixed 4 MiB / 32 MiB files read and stream byte for byte.
  Unfinished 0.33 local-staged uploads (pending local nodes backed by
  `staging/<jobId>.enc`) resume through the transfer queue, appear in your
  library, and are cleaned up on cancel or when their staging source is gone.
  Restore drops pending-only snapshot rows defensively.
- **Same release key and update path:** Signed with the existing Orbit release
  key, so 0.32.0 and 0.33.x installs update in place and keep local data.

## Verification

- Release APK is built, signed (`CN=Orbit`), verified (arm64-v8a and x86_64,
  `libtdjson.so` arm64 only, bundled Telegram credentials present), and
  published by `.github/workflows/release.yml` on tag `v0.33.3`.
- SHA-256 of `Orbit.apk`: stamped automatically by the release workflow.
- Local signed verification build: `0.33.3+48` (`CN=Orbit`,
  `16c7f9a8...bece23`, `arm64-v8a` and `x86_64`, `libtdjson.so` arm64 only,
  `58,503,190` bytes, SHA-256
  `0de9b844e45d76761e4a2cbda8ba85248e9e447b76365e29e65458643c293385`) built
  with the bundled Telegram defines; both credential values are present in
  `lib/arm64-v8a/libapp.so` and `lib/x86_64/libapp.so`.
- Local verification: `dart format` clean (240 app files, 0 changed), `flutter
  analyze` clean, `dart analyze` and `dart test` green in `tool/orbit_cli`
  (9/9 passed), full `flutter test --concurrency=1` green (1,026 passed, 23
  opt-in skipped, 0 failed, 0 SQLCipher skips), and `flutter build apk
  --debug` clean.
- Compatibility vectors added: schema v6 to v7 migration, 0.33 gzip and chunked
  metadata snapshots, local gateway WAL recovery, 4 MiB / 32 MiB mixed part
  geometry, 32 MiB bundle streaming, pending local-staged read and range
  stream, 0.33 `encryptedLocal` queue resume, pending job cleanup, and pending
  snapshot restore filtering.
- Not verified live on a physical ARM64 Android device or live Telegram
  account: in-place install from 0.32.0 and 0.33.2, real Telegram sign-in with
  bundled credentials on a fresh install, live 0.33 vault reopening and
  pending-upload resume, multi-GB upload and process-kill resume, FloodWait,
  second-device restore, and restored remote video playback.

## Notes

- Existing vaults, files, and settings stay intact. Database schema upgrades
  automatically from version 6 to version 7 with additive nullable columns and
  indexes.
- Existing 4 MiB and 32 MiB vaults, legacy and gzip snapshots, single-op and
  batched metadata logs, flat and sharded thumbnail caches, and WAL gateway
  indexes stay readable.
- Android 8.0 or newer and a 64-bit phone are required.
