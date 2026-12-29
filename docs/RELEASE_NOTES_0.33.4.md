# Orbit 0.33.4

Orbit 0.33.4 fixes vault reopening after the 0.33.3 update. Vaults with files
already on the phone open from the encrypted local library without waiting on the
primary Telegram channel check. A pending migration restore still needs the
network to finish.

## What changed

- **Vaults skip the remote channel check:** Reopening a Telegram-backed vault
  whose files are already in the local library no longer waits on the primary
  Telegram channel metadata check. A slow or offline network, rate limit, or
  unreadable channel history no longer blocks that launch path with "The vault
  files could not be read. Try again." Pending migration restoration still loads
  backup metadata from Telegram and needs a network connection.
- **Keeps 0.33.3 behavior:** Bundled Telegram sign-in with only a phone number
  and code, the stable 0.32.0 interface, and read compatibility for 0.33.2
  vaults, files, and queued uploads are unchanged.

## Verification

- Release APK is built, signed (`CN=Orbit`), verified (arm64-v8a and x86_64,
  `libtdjson.so` arm64 only, bundled Telegram credentials present), and
  published by `.github/workflows/release.yml` on tag `v0.33.4`.
- Regression test: reopening a Telegram-backed vault with local nodes skips a
  failing remote metadata probe and does not surface a `GatewayFailure`.
- Local checks: `dart format`, `flutter analyze`, and full `flutter test
  --concurrency=1`.
- Not verified live on a physical ARM64 Android device or live Telegram account:
  in-place update over 0.33.3, offline launch of an existing vault on a phone,
  bundled-credential sign-in on a fresh phone, multi-GB upload and process-kill
  resume, FloodWait, second-device restore, and restored remote video playback.
