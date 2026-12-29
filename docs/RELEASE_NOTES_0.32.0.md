# Orbit 0.32.0

Orbit 0.32.0 brings a calmer Samsung One UI-inspired OLED redesign across the
app, a new welcome carousel, a dedicated Folders view, floating pill toasts
with swipe-to-dismiss, smoother navigation and predictive back, and broad
performance, scalability, and accessibility improvements.

## What changed

- **Calmer true-black OLED Home:** Plain top row with the menu drawer, new
  folder, import, and transfers buttons; a Material 3-style Recent carousel
  with rounded edge peeking cards; clean monochrome category cards; and
  Collections (Folders, Favorites, Safe folder) plus Utilities (Trash, Storage)
  with no clutter below.
- **Dedicated Folders view:** Root folders now open inside **Collections >
  Folders** with sorting, filtering, grid/list toggle, drag-and-drop, multi-select,
  and hardware Back stepping back to Folders before Home.
- **Redesigned Welcome & brand:** New three-slide Welcome onboarding carousel
  with pure-black OLED artwork, updated Orbit logo, pure-black adaptive
  launcher icons with Android 13+ monochrome support, and matching black cold
  launch splash.
- **Floating pill toasts:** Compact stadium toasts with semantic status dots,
  tinted action pills, smooth entrance motion, and effortless left, right, or
  down swipe-to-dismiss. Action toasts stay open when accessibility navigation
  is enabled.
- **Archive & unified calm surfaces:** Hidden items are now labeled **Archive**
  (with Spanish fixed to **Archivados**). Category, Recent, Search, Viewer,
  Transfers, Storage, Health, Trash, Tags, Favorites, Recovery phrase, Update
  sheet, and Settings now share one calm OLED surface language and consistent
  bottom sheets.
- **Smoother navigation & gestures:** Restored Android predictive back, pager
  tab slides and fade-through transitions, spring press feedback honoring
  reduced motion, smooth thumbnail-to-full-image crossfade with no black flash,
  and hardware Back on Recent or Settings returning to Home.
- **Faster scrolling & better scalability:** Large lists in Transfers, Move/Copy
  picker, Storage, Health, Tags, and History now virtualize lazily; carousel,
  toast, onboarding, and progress animations avoid unnecessary redraws; and
  search, archive extraction, and rewind skip redundant work.
- **Accessibility & localization:** Larger 48 dp touch targets across headers,
  viewer controls, search clear, onboarding indicators, and Settings; better
  200% text scaling across Transfers, headers, Update sheet, and Recovery
  phrase; high-contrast busy button spinners; pluralized transfer error
  summaries; and localized onboarding slide labels in English, Spanish, and
  Hindi.

## Verification

- Release APK is built, signed (`CN=Orbit`), verified (arm64-v8a and x86_64,
  `libtdjson.so` arm64 only), and published by `.github/workflows/release.yml`
  on tag `v0.32.0`.
- SHA-256 of `Orbit.apk`: stamped automatically by the release workflow.
- Local signed verification build: `0.32.0+44` (`CN=Orbit`, `16c7f9a8...bece23`,
  `arm64-v8a` and `x86_64`, `libtdjson.so` arm64 only, `58,434,190` bytes,
  SHA-256 `ba8bf17da1fac079095b93ec60b551c93d2a08a211a0e3239834ee75d14ea1ae`).
- Local & PR #59 verification: `dart format` clean (236 files, 0 changed),
  `flutter analyze` clean, full `flutter test --concurrency=1` green (1,002
  passed, 19 opt-in skipped, 0 failed, 0 SQLCipher skips), and debug APK built
  cleanly.
- PR #59 CI checks all green: `test`, `cli`, `analyze (java-kotlin)`,
  `analyze (javascript-typescript)`, `analyze (actions)`, `CodeQL`, and
  `gitleaks`.
- Screenshots in `docs/img/` refreshed at 1080×2400 from Orbit 0.32.0
  (`video.png` remains from the unchanged Media3 emulator build).
- Not verified live on a physical ARM64 Android device: Android 14+ predictive
  back gesture feel, 120 Hz carousel and onboarding swipe smoothness, adaptive
  launcher icon sizing on Android 13+ themed launchers, toast swipe haptics,
  Media3 hardware playback, and live Telegram large transfers, process-kill
  resume, FloodWait, second-device restore, and restored remote video playback.

## Notes

- Existing vaults, files, and settings stay intact. No database schema version
  bump.
- Same Orbit release signing key as 0.31.3, so updates install in place.
- Android 8.0 or newer and a 64-bit phone are required.
