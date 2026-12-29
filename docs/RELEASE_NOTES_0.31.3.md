# Orbit 0.31.3

Orbit 0.31.3 redesigns Settings into calm, uncluttered sub-pages, simplifies the
Home header with a full-height slide-in menu drawer, and fixes tab restoration
after unlocking the app.

## What changed

- **Cleaner Settings:** Settings now uses calm true-black OLED cards in dark
  mode, more breathing room inside and between rows, simple outline icons, and
  short status values instead of long descriptions.
- **Dedicated Settings pages:** Appearance (with `System | Light | Dark` and
  `Orbit blue` / `Dynamic` preview cards), Security, Backup, Language, and About
  (updates, where files live, design gallery, source code, MIT license, and
  Telegram API notice) each open cleanly on their own page.
- **Simpler Home header and drawer:** Replaced the Orbit logo, health badge, and
  three-dot menu on Home with a top-left menu button that opens a full-height,
  half-screen drawer including quick access to Trash, Favorites, Hidden items,
  Tags, Storage, and Health.
- **Live storage totals in Settings:** Storage and Trash sizes now update
  automatically as files are imported, trashed, or restored.
- **App lock tab restore fix:** Restoring the Settings or Recent tab after
  unlocking no longer shows a blank black screen above the bottom bar (#44).

## Verification

- Release APK is built, signed (`CN=Orbit`), verified (arm64-v8a and x86_64,
  `libtdjson.so` arm64 only), and published by `.github/workflows/release.yml`
  on tag `v0.31.3`.
- SHA-256 of `Orbit.apk`: stamped automatically by the release workflow.
- PR #46 checks all green: `ci/test`, `ci/cli`, `secret-scan/gitleaks`, and
  `CodeQL`.
- PR #46 local checks: `dart format` (231 files, 0 changed), `flutter analyze`
  clean, full `flutter test --concurrency=1` (with host `ORBIT_SQLCIPHER_LIB`)
  passed (970 passed, 2 skipped by design; updated `shell_accessibility_test`
  5/5, `app_shell_restore_tab_test` 2/2, and CodeRabbit follow-up targeted suite
  46/46), and `flutter build apk --debug` clean.
- Not verified live on a physical ARM64 Android device or emulator: OLED
  contrast, Android 12+ wallpaper seed tinting, drawer swipe/back feel,
  TalkBack focus order, and scrollable info sheets at 200% text in landscape.

## Notes

- Existing vaults, files, and settings stay intact. No database schema version
  bump.
- Same Orbit release signing key as 0.31.2, so updates install in place.
- Android 8.0 or newer and a 64-bit phone are required.
