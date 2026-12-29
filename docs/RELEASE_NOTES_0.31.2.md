# Orbit 0.31.2

Orbit 0.31.2 is a performance, scrolling, import, and video playback release.
It moves heavy encryption and networking off the main screen, makes large file
lists and galleries scroll smoothly, and speeds up video startup and seeking.

## What changed

- **Smoother browsing and scrolling:** File lists only build the rows you can
  see, gallery layouts and icons are cached, warm thumbnails appear
  immediately, folder/tag/search/trash queries are faster, and database writes
  no longer stall scrolling in large libraries.
- **Faster imports and thumbnail generation:** Encryption, parity encoding, and
  Telegram networking now run in the background instead of freezing the screen;
  photo thumbnails decode directly at thumbnail size on Android; and multi-file
  imports batch vault index updates safely with crash-safe recovery.
- **Faster, more reliable video playback:** Video startup runs stream setup,
  player creation, and saved-position lookup together with tuned buffering,
  concurrent block reads, look-ahead prefetching, cleaner disconnect handling,
  and progress-aware Telegram downloads.
- **Snappier image viewer:** Gallery transitions stay smooth without rebuilding
  the viewer, and photos hand off instantly instead of waiting for full decode.

## Verification

- Release APK: 58,003,996 bytes (58.0 MB), versionCode 42, versionName 0.31.2,
  signed with the Orbit release key (`CN=Orbit`, certificate SHA-256
  `16c7f9a8ea21653625cf56ebc8fd95e7b4ce0cb9a63b574cfb44f83164bece23`),
  arm64-v8a and x86_64, `libtdjson.so` arm64 only, minSdk 26, targetSdk 34.
- SHA-256 of `Orbit.apk`: 1cde776eff3d4d7573904c81572fc4eda2ee6c72b6d978986e177878f36dbce9
- Built-in credential check: both `ORBIT_TELEGRAM_API_ID` and
  `ORBIT_TELEGRAM_API_HASH` are present in `lib/arm64-v8a/libapp.so`.
- Full app suite: 970 tests passed, 2 skipped by design
  (`tdlib_ffi_spike_test.dart` and `benchmark_gate_test.dart`; host SQLCipher
  ran under WAL and passed with 0 skips). Recovery CLI: 9/9 tests passed.
  `flutter analyze`, `dart analyze`, `dart format` gate (231 app files, 2 CLI
  files), and `flutter build apk --debug` clean.
- Desktop 200k-node Drift benchmark (`ORBIT_BENCH=1`): `folder_open_p95_ms=1.371`,
  `wide_folder_p95_ms=189.7`, `search_p95_ms=1.44`.
- Android 14 x86_64 emulator checks: 20k-node SQLCipher integration benchmark
  passed; debug smoke imported an image and `sample.mp4` and played/sought via
  Media3 cleanly; signed release `0.31.2+42` installed and launched with no
  crashes or ANRs, compiled manifest confirms `android:allowBackup="false"`, and
  `bmgr backupnow com.sachind6.orbit` returned `Backup is not allowed`.
- Not verified live on a physical ARM64 Android device or live Telegram account:
  remote TDLib video streaming/seeking, concurrent `downloadFile` recovery under
  live load, multi-GB imports with `libsodium.so` isolates on ARM64,
  `TdlibIsolateSession` live sign-in/reopen, native EXIF rotation on real
  camera photos, Android-only async local write paths with `flush: true`, and
  in-place upgrade over an existing live vault.

## Notes

- Existing vaults, files, and settings stay intact. No database schema version
  bump.
- Same Orbit release signing key as 0.31.1, so updates install in place.
- Android 8.0 or newer and a 64-bit phone are required, as in 0.31.1.
