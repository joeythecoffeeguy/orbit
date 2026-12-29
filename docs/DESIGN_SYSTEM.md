# Orbit design system v4.2

Material 3 × Samsung One UI hybrid with calm, true-black OLED surfaces shared across Home, Library views, Settings, sheets, and menus. Material 3 supplies the tonal color engine, Android 12+ dynamic wallpaper seed support (with Orbit blue fallback), bundled typography, dual-state outlined/filled icons, and emphasized/spring motion curves. One UI supplies calm viewing-versus-interaction ergonomics, rounded focus-block cards (`CleanMetrics.cardRadius = 24dp`, `OrbitRadii.large = 26dp`), bottom-anchored compact confirm dialogs, the `13sp` readability floor, drag-up-for-details image inspection, and scroll-hidden selection actions. See [`docs/adr/ADR-009-m3-oneui-hybrid-design-system.md`](adr/ADR-009-m3-oneui-hybrid-design-system.md).

## Tokens

Spacing follows a 4-point grid: `space1=4, space2=8, space3=12, space4=16, space5=20, space6=24, space8=32, space12=48`. Shared values: `OrbitSpacing.page=16`, `row=12`, `section=20`.

Radii (`OrbitRadii`): `small=12`, `tile=12`, `gridTile=10`, `medium=18`, `large=26`, `dialog=28`, `xl=28`, `sheet=28`, `toast=16`, `nav=32`, `full=999`. Calm grouped cards (`CleanGroupCard`, `CleanSliverCard`, `CleanSliverList`) use `CleanMetrics.cardRadius=24`.

Typography (`OrbitSans`): Bundled static **Plus Jakarta Sans** (`400`, `500`, `600`, `700`, OFL) in `app/assets/fonts/` with `Noto Sans Devanagari` / `sans-serif` fallback for Hindi. `displayMedium=36`, `displaySmall=30`, `headlineMedium=24`, `headlineSmall=21`, `titleLarge=19`, `titleMedium=16`, `titleSmall=14.5`, `bodyLarge=16`, `bodyMedium=14.5`, `bodySmall=13`, `labelLarge=14.5`, `labelMedium=13`, `labelSmall=12` (uppercase section labels only). Sizes, counts, clocks, percentages, speeds, and ETAs use `orbitTabularStyle` (`FontFeature.tabularFigures()`). Dynamic text scaling is supported to 200 percent.

Color light (default Orbit blue fallback):
- Canvas `background` / `settingsBackground`: `#F3F5F9`
- Inset `surface` / `settingsWell`: `#E8EDF5`
- Focus block `surfaceRaised` / `settingsCard` / `homeCard`: `#FFFFFF`
- `hairline`: `#E0E5EE`, `settingsCardBorder`: `hairline @ 75%`, `settingsDivider`: `hairline @ 85%`
- `textPrimary`: `#17191E`, `textSecondary`: `#474D57`
- `accent`: `#0B57D0`, `onAccent`: `#FFFFFF`, `accentSoft`: `#DCE8FD`, `accentAlt`: `#3E82F7`, `accentEdge`: `#7FB0F8`
- `danger`: `#B3261E`, `success`: `#0D6B4B`, `warning`: `#9A4406`
- `toastBackground`: `#1C2026`, `toastForeground`: `#FFFFFF`, `toastAction`: `#8BB8FF`, `toastPill`: `#FFFFFF` (`border: hairline`)

Color dark (true-black OLED surfaces):
- Core palette: `background` `#080808`, `surface` `#15171B`, `surfaceRaised` `#1D2026`, `hairline` `#2B2F38`
- Calm OLED tokens (when dynamic color seed is null; softly tinted from wallpaper seed when enabled):
  - `settingsBackground`: `#000000`
  - `settingsCard` / `homeCard`: `#0D0E11`
  - `settingsWell`: `#08090B`
  - `settingsSubtleButton` / `homeCardIcon`: `#121418`
  - `settingsSegmentActive`: `#16181D`, `settingsSegmentBorder`: `#24272E`
  - `settingsCardBorder` / `homeCardBorder`: `white @ 4.5%`
  - `settingsDivider` / `homeCardDivider`: `white @ 5.5%`
  - `settingsCta`: `#2563EB` (`settingsCtaForeground`: `#FFFFFF`)
  - `toastPill`: `#14161B` (`toastPillBorder`: `white @ 8.5%`)
- Text & semantic: `textPrimary` `#F0F2F5`, `textSecondary` `#B2B8C2`, `accent` `#8BB8FF`, `onAccent` `#06254D`, `accentSoft` `#1C2B42`, `accentAlt` `#6EA5FA`, `accentEdge` `#8BB8FF`, `danger` `#FF7B76`, `success` `#52D692`, `warning` `#F7BD52`
- `toastBackground`: `#262A32`, `toastForeground`: `#F0F2F5`, `toastAction`: `#8BB8FF`

Fixed dark viewer chrome (`OrbitViewerColors`): `chrome` `#16171A`, `menu` `#1B1B1E`, `menuRaised` `#242428`, `text` `#FFFFFF`, `textMuted` `#B8BBC2`, `accent` `#9CC4FF`, `divider` `white @ 20%`, `danger` `#FF8A80`.

Dynamic color: On Android 12+ (API 31+), `MainActivity.kt` exposes `orbit/dynamic_color` returning `android.R.color.system_accent1_500`. `DynamicColorStore` (`dynamic_color_v1`) defaults to `true` and can be toggled in Settings > Appearance. `_derivePalette` tints surfaces lightly while keeping dark canvases deep OLED and steps HSL lightness until every foreground/surface pair, `(onAccent, accent)`, and `(accent, accentSoft)` clears WCAG AA (`>= 4.5:1`), verified in `test/ux_polish_test.dart`.

## Surfaces & Navigation

- **Shared clean surfaces (`app/lib/ui/clean_surfaces.dart`):** `CleanPageScaffold`, `CleanPageHeader`, `CleanCircleButton` (visual rim `44dp`, guaranteed `>= 48×48dp` hit target), `CleanGroupCard`, `CleanSliverCard`, `CleanSliverList`, `CleanDivider`, `CleanSectionLabel`, `CleanRow`, `CleanInlineError`, `CleanEmptyCard`, and `CleanSearchField`. Persistent chrome uses flat focus blocks with hairline rims; zero scrolling backdrop blur.
- **Sheets (`bottomSheetTheme` in `app/lib/ui/theme.dart`):** `settingsBackground` fill, `showDragHandle: true` (`36×4dp`), rounded `28dp` top corners with `settingsCardBorder` rim, zero elevation.
- **Floating shell (`app/lib/app_shell.dart`):** Three-tab navigation capsule (`Library`, `Recent`, `Settings`) paired with a detached bottom search pill (`nav-search`), non-blocking bottom-edge fade dissolve, and mobile **Back** returning to Home from secondary tabs. Wide layouts (`>= 720dp`) switch to a `NavigationRail` and persistent `LibrarySidebar`.
- **Tab & route transitions:** `_TabViewport` handles pager slide + fade-through transitions with `TickerMode` gating inactive tabs. Push/pop uses `OrbitPageTransitionsBuilder` with Android predictive-back gesture forwarding (`_OrbitPredictiveBackDetector`), while the viewer uses `OrbitPageRoute(fadeThrough: true)` so shared `Hero` flights read as container transforms.
- **Feedback (`OrbitToast`):** Stadium pill (`toastPill`, `28dp` radius, `toastPillBorder`) with 3-way swipe-to-dismiss (left, right, down) and no stacking.
- **Cold launch:** Android light launch theme uses `#F3F5F9`; night launch theme uses `#080808`.

## Components & Screens

- **Icons:** `OrbitIcon` renders `1.85` rounded strokes with dual-state `filled: true` silhouettes using `fill-rule="evenodd"`.
- **Home (`LibraryScreen`):** Plain top row (Library drawer button on the left; new folder, import, and transfers actions on the right), Library drawer on narrow screens / `LibrarySidebar` on wide screens, M3-style `_RecentCarousel` with snap physics, monochrome 2/4-column **Categories** cards, **Collections** (Folders, Favorites, Safe folder), **Utilities** (Trash, Storage), and root Folders view with unified `Sort | Filter | View` capsule and lazy grouped list rows.
- **Timeline grids (`RecentScreen`, `CategoryScreen`):** `OrbitFilterTabs` stadium filter pills, top-right view/transfers controls, `OrbitMasonrySliver` natural-aspect packing with `4dp` gutters, `OrbitRadii.gridTile` (`10dp`) tile corners, tabular size scrims (`orbitTabularStyle`), `Hero` tags (`recent-${id}`, `category-${id}`), and haptic month scrubbing (`OrbitTimelineScroll`).
- **Selection mode:** Inverse tonal `FileSelectionBar` paired with `OrbitScrollActivityTracker` + `OrbitScrollVisibility` so the toolbar hides during drag-scrolling and springs back on release.
- **Viewer (`ViewerScreen` and companions):** Fixed dark chrome (`OrbitViewerColors`) over photos/video, `>= 48×48dp` chrome circle button hit targets, smooth thumbnail-to-full-image crossfade (`_SmoothPreviewImage`, keeping cached thumbnails mounted until the 120ms opacity fade finishes or swapping immediately under reduced motion), filmstrip using `OrbitViewerColors`, dark `ViewerOverflowMenu` over media even in light mode, `CleanCircleButton` and lazy `ListView.separated` history sheet in `viewer_actions.dart`, `CleanGroupCard` tracks sheet in `media_view.dart`, `CleanGroupCard` sections (`CleanMetrics.cardRadius`) in `document_reader.dart`, downward drag-to-dismiss (`SpringSimulation(OrbitMotion.springSnappy, ...)`), and upward drag-for-details.
- **Dialogs:** `OrbitConfirmDialog` anchors at the bottom on compact phones (`< 600dp` width) with upward slide/fade and centers on wider layouts (`>= 600dp`, `maxWidth: 400`). Destructive buttons read `Theme.of(context).colorScheme.onError`.
- **Onboarding:** Three-slide JPEG carousel (`assets/onboarding/vault_core.jpg`, `channel_bridge.jpg`, `recovery_key.jpg`) honoring `MediaQuery.disableAnimations` reduced motion.

## Motion (`app/lib/ui/motion.dart`)

- Curves: `emphasized` (`Cubic(0.2, 0.0, 0.0, 1.0)`), `emphasizedDecelerate` (`Cubic(0.05, 0.7, 0.1, 1.0)`), `emphasizedAccelerate` (`Cubic(0.3, 0.0, 0.8, 0.15)`).
- Springs: `springSnappy` (`mass: 1, stiffness: 520, damping: 32`), `springGentle` (`mass: 1, stiffness: 320, damping: 28`).
- Durations: `fast=140ms`, `medium=240ms`, `slow=360ms`; `OrbitPageRoute` pushes `300ms` / reverse `260ms` (`120ms` plain fade under reduced motion).

## Rules

- Preserve existing widget `Key`s and semantics labels.
- No literal hex `Color(0x...)` colors in feature screens; use `OrbitColors`, `OrbitViewerColors`, and `Theme.of(context).colorScheme`.
- Keep interactive hit targets `>= 48×48dp` (e.g., `CleanCircleButton` and viewer chrome buttons).
- Support dynamic text scaling to 200% and reduced motion (`MediaQuery.disableAnimations`).
- No scrolling backdrop blur and no infinite animations.
- Every non-folder row shows a thumbnail when available (`FileTile` / `ThumbnailImage`).
- Destructive actions confirm via `OrbitConfirmDialog`; waiting actions show busy states and ignore double taps.
- Update EN, ES, and HI ARBs together, run `flutter gen-l10n`, and commit `app/lib/l10n/gen/`.
