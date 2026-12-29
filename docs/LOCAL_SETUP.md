# Local Development Setup

This guide gets Orbit running locally so you can build, test, and open pull
requests with minimal friction. It mirrors the exact versions and checks run by
CI (`.github/workflows/ci.yml`).

> Looking for architecture details or agent rules? See
> [`CONTRIBUTING.md`](../CONTRIBUTING.md) and
> [`docs/AGENT_GUIDE.md`](AGENT_GUIDE.md).

## 1. Prerequisites

| Tool | Required version | Notes |
| --- | --- | --- |
| **Git** | Any recent | Needed to clone and branch off `main`. |
| **Flutter** | **3.24.5** (includes **Dart 3.5.4**) | Pinned in CI. Make sure `flutter` and `dart` are on your `PATH`. |
| **Java (JDK)** | **17** (e.g., Temurin 17) | Required for Android Gradle builds. |
| **Android SDK** | Platform API **35** (`compileSdk`), min API **26** | Install via Android Studio or `sdkmanager`. |
| **Android NDK** | **27.1.12297006** | Needed to build native plugins (e.g., `pdfrx`). |
| **CMake** | **3.22.1** | Needed alongside NDK 27. |
| **Emulator or device** | Android 8.0+ (API 26), **64-bit** (`arm64-v8a` or `x86_64`) | 32-bit ABIs (`armeabi-v7a`, `x86`) are excluded in `build.gradle`. |
| **Node.js + npm** | Recent LTS *(optional)* | Only needed to run Android end-to-end tests in `app/e2e/`. |

Verify your base toolchain:

```bash
flutter --version   # Expect Flutter 3.24.5 / Dart 3.5.4
java -version       # Expect version 17
adb devices         # Optional: confirms an emulator or device is connected
```

If you use Android Studio's SDK manager, install **NDK (Side by side)
`27.1.12297006`** and **CMake `3.22.1`**. From the command line:

```bash
yes | "${ANDROID_HOME}/cmdline-tools/latest/bin/sdkmanager" --licenses
"${ANDROID_HOME}/cmdline-tools/latest/bin/sdkmanager" --install \
  "ndk;27.1.12297006" "cmake;3.22.1"
```

## 2. Fork, clone, and install dependencies

1. Fork `SachinD6/orbit` on GitHub and clone your fork:

   ```bash
   git clone https://github.com/<your-username>/orbit.git
   cd orbit
   git checkout -b fix/my-change
   ```

2. Install Flutter dependencies for the app:

   ```bash
   cd app
   flutter pub get
   ```

3. *(Optional)* If you plan to touch the offline recovery CLI:

   ```bash
   cd ../tool/orbit_cli
   dart pub get
   ```

## 3. Set up host libraries for full tests

You can run most widget tests immediately, but **two native libraries** are
needed on your host machine so crypto and encrypted database tests do not skip:

- **`libsodium`** for the native crypto and performance-floor tests.
- **SQLCipher** for encrypted Drift database and migration tests.

### Linux (Ubuntu / Debian)

Install build tools and `libsodium`:

```bash
sudo apt-get update
sudo apt-get install -y build-essential curl libssl-dev libsodium23 libsodium-dev
```

> `libsodium-dev` adds the `libsodium.so` symlink that Dart's FFI loader opens
> in host tests (`app/test/crypto_wipe_test.dart`,
> `app/test/sodium_crypto_test.dart`).

Build host SQLCipher into `app/build/sqlcipher_host/libsqlcipher.so` (the exact
amalgamation, checksum, and flags used by CI):

```bash
cd app
mkdir -p build/sqlcipher_host
curl -fsSL -o build/sqlcipher_host/sqlcipher.c \
  https://fsn1.your-objectstorage.com/simon-public/assets/sqlcipher/v4_10_0.c
echo "ea4ad61eb636a3b6b0a4d8a1b57b51af187ac8724fe853bd9ce58c7ee4054bd62c4e6d7d11788c8af9ff8e95c6a52eb36a41062172022bc1cbc0567de0aec8c1  build/sqlcipher_host/sqlcipher.c" \
  | sha512sum -c -
gcc -shared -fPIC -O2 \
  -DSQLITE_HAS_CODEC \
  -DSQLITE_EXTRA_INIT=sqlcipher_extra_init \
  -DSQLITE_EXTRA_SHUTDOWN=sqlcipher_extra_shutdown \
  -DHAVE_STDINT_H -DSQLITE_DQS=0 -DSQLITE_THREADSAFE=1 \
  -DSQLITE_DEFAULT_MEMSTATUS=0 -DSQLITE_TEMP_STORE=2 \
  -DSQLITE_MAX_EXPR_DEPTH=0 -DSQLITE_OMIT_AUTHORIZATION \
  -DSQLITE_OMIT_DECLTYPE -DSQLITE_OMIT_DEPRECATED \
  -DSQLITE_OMIT_PROGRESS_CALLBACK -DSQLITE_OMIT_SHARED_CACHE \
  -DSQLITE_OMIT_TCL_VARIABLE -DSQLITE_UNTESTABLE \
  -DSQLITE_ENABLE_DBSTAT_VTAB -DSQLITE_ENABLE_FTS5 \
  -DSQLITE_ENABLE_JSON1 -DSQLITE_ENABLE_RTREE \
  build/sqlcipher_host/sqlcipher.c \
  -lcrypto -lpthread -lm \
  -o build/sqlcipher_host/libsqlcipher.so
```

If you store `libsqlcipher.so` elsewhere, point tests at it with:

```bash
export ORBIT_SQLCIPHER_LIB=/path/to/libsqlcipher.so
```

See [`app/test/sqlcipher_host.dart`](../app/test/sqlcipher_host.dart) for the
search order.

### macOS / Windows

- **macOS:** `brew install libsodium` provides libsodium; SQLCipher can be
  installed via Homebrew (`brew install sqlcipher`), though `sqlcipher_host.dart`
  currently overrides `OperatingSystem.linux` only. Running the full database
  suite on Linux (or WSL2 / Docker) matches CI.
- **Windows:** WSL2 (Ubuntu) using the Linux steps above is the easiest way to
  run the complete host test suite cleanly. Android builds work natively on
  Windows, macOS, and Linux.

## 4. Run Orbit locally

Boot a 64-bit Android 8.0+ emulator or connect a phone with USB debugging
enabled, then pick one of the two modes below from `app/`.

### Option A — Quick local vault (recommended for UI, theming, and bug fixes)

Pass `--dart-define=ORBIT_E2E=1` to enable a local-vault creation button on the
Welcome screen. This lets you explore Library, Settings, Trash, viewers, and
themes **without** Telegram credentials or building `libtdjson.so`:

```bash
cd app
flutter run --dart-define=ORBIT_E2E=1
```

> `ORBIT_E2E=1` only affects dev/test builds. Normal debug and release builds do
> not show the local-vault button on Welcome.

### Option B — Live Telegram sign-in (only needed for TDLib / cloud changes)

Two native details matter when working on live Telegram sign-in:

1. **`libsodium.so` is already checked in** for `arm64-v8a` and `x86_64` under
   `app/android/app/src/main/jniLibs/`. You do not need to build it.
2. **`libtdjson.so` is gitignored** (`.gitignore`), so a fresh clone does not
   include it. To test real Telegram sign-in on device or emulator, build
   `libtdjson.so` following
   [`app/docs/TDLIB_FFI_SPIKE.md`](../app/docs/TDLIB_FFI_SPIKE.md) and place it
   at:
   - `app/android/app/src/main/jniLibs/arm64-v8a/libtdjson.so` (physical device)
   - `app/android/app/src/main/jniLibs/x86_64/libtdjson.so` (x86_64 emulator)
3. Run with your own Telegram API credentials from https://my.telegram.org (or
   enter them on the sign-in screen). **Never commit real credentials:**

   ```bash
   cd app
   flutter run \
     --dart-define=ORBIT_TELEGRAM_API_ID=123456 \
     --dart-define=ORBIT_TELEGRAM_API_HASH=your_hash_here
   ```

> Release builds require the maintainer signing keystore in
> `app/android/key.properties` (see [`docs/RELEASE.md`](RELEASE.md)). Debug
> builds work without it.

## 5. Verify your changes

Run the exact CI checks from `app/` before opening a pull request:

```bash
cd app
flutter pub get
find lib test -name '*.dart' -not -path 'lib/l10n/gen/*' -print0 \
  | xargs -0 dart format --output=none --set-exit-if-changed
flutter analyze
flutter test --concurrency=1
flutter build apk --debug
```

Note: always pass `--concurrency=1` to `flutter test` — some widget tests are
timing-sensitive in parallel.

### Optional suites

**Offline recovery CLI** (from `tool/orbit_cli/` when touched):

```bash
cd tool/orbit_cli
dart pub get
dart format --output=none --set-exit-if-changed bin test
dart analyze
dart test
```

**Android end-to-end tests** (requires a booted emulator with `sample.mp4` in
its `Download/` folder; see [`app/e2e/README.md`](../app/e2e/README.md)):

```bash
cd app
flutter build apk --debug --dart-define=ORBIT_E2E=1
cd e2e
npm install
npm test
```

Set `ORBIT_E2E_DEVICE` if more than one emulator/device is attached.

## 6. Code generation cheatsheet

| What you changed | Command (run from `app/`) | Commit generated output? |
| --- | --- | --- |
| UI strings (`lib/l10n/app_{en,es,hi}.arb`) | `flutter gen-l10n` | Yes (`lib/l10n/gen/`) |
| Drift schema (`lib/db/database.dart`) | `dart run build_runner build --delete-conflicting-outputs` | Yes (`lib/db/database.g.dart`) |
| Layout goldens | `flutter test --update-goldens test/responsive_layout_test.dart` | Yes, after visually checking the PNG diff |

## 7. Common troubleshooting

| Problem | Fix |
| --- | --- |
| `flutter: command not found` | Add your Flutter `3.24.5/bin` directory to `PATH` (for example, `export PATH="$HOME/flutter-sdk/bin:$PATH"`). |
| Database tests show as **skipped** | Build host SQLCipher (step 3) or set `ORBIT_SQLCIPHER_LIB`. A skipped database test is not proof. |
| `libsodium did not load` in tests | On Debian/Ubuntu, install **both** `libsodium23` and `libsodium-dev` so `libsodium.so` exists. |
| `flutter test` fails intermittently | Re-run with `--concurrency=1`. Parallel widget tests can flake on timing. |
| Release build fails complaining about `key.properties` | Expected without maintainer signing keys. Use `flutter build apk --debug` for local development. |
| Telegram sign-in fails to load `libtdjson.so` | Build `libtdjson.so` per [`app/docs/TDLIB_FFI_SPIKE.md`](../app/docs/TDLIB_FFI_SPIKE.md), or use `--dart-define=ORBIT_E2E=1` for local-vault UI work. |
| App fails to load crypto on a 32-bit emulator | Use a 64-bit (`arm64-v8a` or `x86_64`) Android 8.0+ emulator/device. |
| `flutter test` runs fine locally, CI fails on format | Run `dart format lib test` (excluding `lib/l10n/gen/`), or the exact `find ... | xargs` check in step 5. |

## 8. Opening a pull request

1. Keep PRs focused on one issue or feature.
2. Push your branch to your fork and open a PR against `main` using
   `.github/PULL_REQUEST_TEMPLATE.md`.
3. Include what you tested (unit/widget output, emulator/device checks, and
   anything still unproven on a real device) plus screenshots for UI changes.
4. Wait for CI checks (`test`, `cli`, format, analyze, CodeQL, secret scan) to
   pass.
