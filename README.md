<p align="center">
  <img src="docs/img/logo.png" width="96" height="96" alt="Orbit">
</p>

<h1 align="center">Orbit</h1>

<p align="center">
  <strong>Private files, encrypted on your phone.</strong><br>
  A calm gallery and full viewers for photos, videos, and documents. Files are locked before storage, in your own private Telegram channel or a local vault. No Orbit account. No server we run.
</p>

<p align="center">
  <a href="https://github.com/SachinD6/orbit/releases/latest"><img src="https://img.shields.io/github/v/release/SachinD6/orbit?style=flat-square&color=6C8CFF" alt="Latest release"></a>
  <a href="https://github.com/SachinD6/orbit/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/SachinD6/orbit/ci.yml?style=flat-square" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/Android-8%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Android 8 or newer">
</p>

<p align="center">
  <a href="https://sachind6.github.io/orbit/"><strong>Download Orbit</strong></a>
  &nbsp;·&nbsp;
  <a href="#screens">Screens</a>
  &nbsp;·&nbsp;
  <a href="docs/INSTALL.md">Install guide</a>
  &nbsp;·&nbsp;
  <a href="#for-developers">Developers</a>
</p>

<p align="center">
  <img src="docs/img/viewer.png" width="230" alt="Orbit image viewer with floating controls, thumbnail filmstrip, and bottom action pill">
  &nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/img/library-dark.png">
    <img src="docs/img/library.png" width="230" alt="Orbit home screen">
  </picture>
  &nbsp;
  <img src="docs/img/video.png" width="230" alt="Orbit video player">
</p>

> [!NOTE]
> **What's new in Orbit 0.33.4:** Reopens Telegram-backed vaults from the encrypted local library without waiting on the primary remote channel check, so a slow or offline network, rate limit, or unreadable channel history no longer blocks launch. Pending migration restoration still needs the network. Keeps bundled Telegram sign-in, the stable 0.32.0 interface, and 0.33.2 vault compatibility. See the [0.33.4 release notes](docs/RELEASE_NOTES_0.33.4.md).

## Why Orbit

- **Locked before storage.** Every file, name, folder, thumbnail, and metadata log is encrypted on the phone with XChaCha20-Poly1305.
- **No Orbit account or server.** Sign in with your own Telegram account, or open an existing local vault. There is no sign-up, subscription, analytics, or crash-reporting SDK.
- **Your storage, your keys.** Encrypted parts live in a private Telegram channel you own, or stay on the device in a local vault. Your 24-word recovery phrase restores them on a new phone.
- **Built for real files.** Photos, videos, audio, PDFs, documents, archives, and other files all open inside one app.

## What you can do

| Area | What Orbit does |
| --- | --- |
| **Home** | Plain top row with slide-in menu drawer, Recent carousel, monochrome category cards with sizes, Collections (Folders, Favorites, Safe folder), and Utilities (Trash, Storage). |
| **Gallery** | Natural-shape masonry grid, pinned date sections, select-all per day, grouped list rows with thumbnails and size and time, and a draggable month scrubber. |
| **Viewer** | Swipe and zoom photos, drag down to dismiss, jump through a thumbnail filmstrip, favorite, rotate, rename, share, or delete from the bottom pill. Overflow actions open in a compact anchored menu. |
| **Details and settings** | A bottom sheet shows the preview, date, format, size, dimensions, and history actions. Viewer settings live in a bottom sheet for thumbnail strip, video autoplay, and video looping. |
| **Video and audio** | Encrypted range streaming through a private loopback server, speed control, subtitles and tracks, PiP, background playback, gesture brightness and volume, and fullscreen modes. A compact bottom pill keeps playback primary while fit, orientation, background, PiP, lock, and fullscreen live in a More sheet. |
| **Documents** | Continuous PDF reading with search and night mode, Word/Excel/PowerPoint/OpenDocument/text previews, ZIP browsing, and optional on-device OCR with tags. |
| **Privacy** | App lock with PIN, pattern, password, or biometrics; screenshot blocking; encrypted database; hidden items; Trash with Undo; Favorites; folder rewind. |
| **Updates** | In-app update check downloads from GitHub and verifies checksum and signing key before Android opens the installer. |

## Screens

| Welcome | Home | Folders |
| --- | --- | --- |
| <img src="docs/img/welcome.png" width="220" alt="Orbit welcome screen with glowing 3D vault emblem and three-slide carousel"> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/img/library-dark.png"><img src="docs/img/library.png" width="220" alt="Orbit OLED home screen with Recent carousel, monochrome categories, and Collections"></picture> | <img src="docs/img/list.png" width="220" alt="Orbit Folders view with pinned header and Sort Filter View capsule"> |
| **Storage** | **Recent** | **Viewer** |
| <img src="docs/img/storage.png" width="220" alt="Orbit storage overview with category and folder breakdown"> | <img src="docs/img/recent.png" width="220" alt="Orbit recent files grid with date headers"> | <img src="docs/img/viewer.png" width="220" alt="Orbit image viewer with floating controls, filmstrip, and bottom action pill"> |
| **File Details** | **Settings** | **Confirm Dialog** |
| <img src="docs/img/details.png" width="220" alt="Orbit file details bottom sheet with preview, format, size, and rename"> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/img/settings-dark.png"><img src="docs/img/settings.png" width="220" alt="Orbit settings screen with grouped OLED cards"></picture> | <img src="docs/img/confirm-dialog.png" width="220" alt="Orbit bottom-anchored confirmation dialog"> |

Screens are captured from Orbit 0.32.0 (unchanged interface in 0.33.4; video player from the unchanged Media3 Android emulator build).

## Install

1. Open **[sachind6.github.io/orbit](https://sachind6.github.io/orbit/)** on your Android phone and tap **Download Orbit for Android**, or grab the APK directly from [Releases](https://github.com/SachinD6/orbit/releases/latest).
2. Open the downloaded `Orbit.apk`.
3. If Android asks, allow installs from your browser or file manager. If Play Protect warns about an unknown app, choose **More details**, then **Install anyway**.
4. Open Orbit, tap **Sign in with Telegram**, and enter your phone number and code. Then create a new vault or restore an existing one with your 24-word recovery phrase.

**Requirements:** Android 8.0 or newer, a 64-bit phone, and free space for the app and your encrypted cache. Orbit 0.33.4 is ~58 MB. Keep extra copies of anything you cannot afford to lose.

## Before you rely on it

- **Orbit is an early preview.** Do not use it as the only copy of important files.
- **Telegram-backed vaults depend on Telegram.** Encrypted parts live in a private channel you own. If you lose access to that account or channel, you need the recovery phrase and another copy of the vault to recover.
- **Local vaults stay on the phone.** Android cloud backup and device transfer are off for privacy. Uninstalling Orbit deletes a local vault. Existing local vaults can move to your Telegram channel from **Settings > Telegram backup**.
- **Large remote transfers still need device proof.** Sign-in, channel setup, and single-part upload and read-back pass live checks. Multi-GB uploads, process-kill resume, Telegram rate limits, second-device restore, and restored remote video playback still need real-device testing. Orbit is not affiliated with Telegram (see [ADR-005](docs/adr/ADR-005-telegram-terms-risk.md)).
- **Update check notice.** On startup, Orbit checks `api.github.com` for newer releases, which sends your IP address and an `Orbit` user agent. There is no toggle to turn this off yet.
- **Sharing leaves the vault.** Share and Open with write a temporary unlocked copy after a warning and clear it before the next share and on startup.
- **No independent security audit yet.** The design and threat model are public so anyone can review them.

## How it works

```mermaid
flowchart LR
  UI[Orbit app] --> DB[(Encrypted local index)]
  UI --> Core[Encryption and sync]
  Core --> Local[On-device vault cache]
  Core -. encrypted backup .-> TG[(Your private Telegram channel)]
  Core --> Stream[Private loopback stream]
  Stream --> Player[Image, video and audio viewers]
```

Files are encrypted on the phone with keys derived from a 24-word recovery phrase, stored safely behind **Settings > Recovery phrase**. The local index is an encrypted cache; the encrypted parts in your Telegram channel or local vault are the durable copy. Media streams through a private loopback server so large videos never need a full plaintext file on disk.

Read [docs/DATA_FORMAT.md](docs/DATA_FORMAT.md), [THREAT_MODEL.md](THREAT_MODEL.md), and [SECURITY.md](SECURITY.md) for the exact cryptography, wire format, and limits.

## For developers

Want to run Orbit locally or contribute? Follow the step-by-step
**[Local development setup guide](docs/LOCAL_SETUP.md)** (exact tool versions,
host libsodium/SQLCipher setup, local-vault dev mode without Telegram keys,
optional TDLib build, and troubleshooting).

Quick start:

```bash
cd app
flutter pub get
flutter run --dart-define=ORBIT_E2E=1   # Local-vault dev mode (no Telegram keys needed)
```

Before opening a pull request:

```bash
cd app
find lib test -name '*.dart' -not -path 'lib/l10n/gen/*' -print0 \
  | xargs -0 dart format --output=none --set-exit-if-changed
flutter analyze
flutter test --concurrency=1
flutter build apk --debug
```

Requires Flutter **3.24.5** (Dart **3.5.4**), Java **17**, Android SDK (API 35,
NDK **27.1.12297006**, CMake **3.22.1**), and host `libsodium`/SQLCipher for
full tests. Release builds require the maintainer keystore in
`app/android/key.properties` (see [docs/RELEASE.md](docs/RELEASE.md)).

| Guide | What is inside |
| --- | --- |
| [docs/LOCAL_SETUP.md](docs/LOCAL_SETUP.md) | Step-by-step local setup, dev modes, tests, and troubleshooting |
| [AGENTS.md](AGENTS.md) | Always-on rules, commands, and task map for coding agents |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Setup, verification gates, invariants, and how changes ship |
| [docs/AGENT_GUIDE.md](docs/AGENT_GUIDE.md) | Architecture, data flows, task recipes, debugging, test map |
| [STATUS.md](STATUS.md) | Release history, verified evidence, and known blockers |
| [ROADMAP.md](ROADMAP.md) | Phase status and upcoming work |
| [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md) | Colors, type, icon family, viewer chrome, components, motion |
| [docs/DATA_FORMAT.md](docs/DATA_FORMAT.md) | Encryption format, blocks, bundles, envelopes, database schema |
| [docs/RELEASE.md](docs/RELEASE.md) | Signing, pre-live checklist, and automated publishing |
| [docs/adr](docs/adr) | Architecture decision records |

## Credits

Viewer and gallery interaction patterns are inspired by [Immich](https://github.com/immich-app/immich) and the floating viewer layout of Samsung Gallery. Orbit's icons, code, and visual assets are original; no third-party code, icons, or images are bundled.

## Contributing and license

Issues and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first and report security vulnerabilities privately as described in [SECURITY.md](SECURITY.md).

Licensed under the [MIT License](LICENSE). Built with Flutter, Drift, SQLCipher, libsodium, Media3, PDFium, and TDLib.
