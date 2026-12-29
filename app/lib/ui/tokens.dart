import 'package:flutter/material.dart';

class _OrbitPalette {
  const _OrbitPalette({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.accentAlt,
    required this.accentEdge,
    required this.danger,
    required this.success,
    required this.warning,
    required this.heroStart,
    required this.heroMid,
    required this.heroEnd,
    required this.heroBorder,
    required this.toastBackground,
    required this.toastForeground,
    required this.toastAction,
  });

  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color hairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color accentAlt;
  final Color accentEdge;
  final Color danger;
  final Color success;
  final Color warning;
  final Color heroStart;
  final Color heroMid;
  final Color heroEnd;
  final Color heroBorder;
  final Color toastBackground;
  final Color toastForeground;
  final Color toastAction;
}

// One UI focus blocks on a calm canvas. Body, secondary, accent, danger,
// success and warning text all clear WCAG AA (4.5:1) on background, surface
// and raised surface. White raised blocks sit on the cool #F3F5F9 canvas.
const _lightPalette = _OrbitPalette(
  background: Color(0xFFF3F5F9),
  surface: Color(0xFFE8EDF5),
  surfaceRaised: Color(0xFFFFFFFF),
  hairline: Color(0xFFE0E5EE),
  textPrimary: Color(0xFF17191E),
  textSecondary: Color(0xFF474D57),
  accent: Color(0xFF0B57D0),
  onAccent: Color(0xFFFFFFFF),
  accentSoft: Color(0xFFDCE8FD),
  accentAlt: Color(0xFF3E82F7),
  accentEdge: Color(0xFF7FB0F8),
  danger: Color(0xFFB3261E),
  success: Color(0xFF0D6B4B),
  warning: Color(0xFF9A4406),
  heroStart: Color(0xFFFFFFFF),
  heroMid: Color(0xFFF3F5F9),
  heroEnd: Color(0xFFE8EDF5),
  heroBorder: Color(0xFFE0E5EE),
  toastBackground: Color(0xFF1C2026),
  toastForeground: Color(0xFFFFFFFF),
  toastAction: Color(0xFF8BB8FF),
);

// One UI true dark: a #080808 OLED canvas with sculptural #1D2026 focus
// blocks. The dark accent is bright, so onAccent is deep blue, not white.
const _darkPalette = _OrbitPalette(
  background: Color(0xFF080808),
  surface: Color(0xFF15171B),
  surfaceRaised: Color(0xFF1D2026),
  hairline: Color(0xFF2B2F38),
  textPrimary: Color(0xFFF0F2F5),
  textSecondary: Color(0xFFB2B8C2),
  accent: Color(0xFF8BB8FF),
  onAccent: Color(0xFF06254D),
  accentSoft: Color(0xFF1C2B42),
  accentAlt: Color(0xFF6EA5FA),
  accentEdge: Color(0xFF8BB8FF),
  danger: Color(0xFFFF7B76),
  success: Color(0xFF52D692),
  warning: Color(0xFFF7BD52),
  heroStart: Color(0xFF232730),
  heroMid: Color(0xFF1D2026),
  heroEnd: Color(0xFF15171B),
  heroBorder: Color(0xFF2B2F38),
  toastBackground: Color(0xFF262A32),
  toastForeground: Color(0xFFF0F2F5),
  toastAction: Color(0xFF8BB8FF),
);

bool _orbitDark = false;
Color? _orbitDynamicSeed;
_OrbitPalette? _seededLight;
_OrbitPalette? _seededDark;

bool get orbitDarkMode => _orbitDark;

/// Sets the palette read by [OrbitColors]. Call before building ThemeData
/// and rebuild widgets that depend on Theme so they pick up the new colors.
void setOrbitDarkMode(bool dark) {
  _orbitDark = dark;
}

/// Android 12+ wallpaper seed, or null for the default Orbit blue.
Color? get orbitDynamicSeed => _orbitDynamicSeed;

/// Sets the wallpaper seed read by [OrbitColors]. Null restores the default
/// Orbit blue palette. Derived palettes are cached per seed.
void setOrbitDynamicSeed(Color? seed) {
  if (seed?.value == _orbitDynamicSeed?.value) return;
  _orbitDynamicSeed = seed;
  _seededLight = null;
  _seededDark = null;
}

_OrbitPalette _activePalette() {
  final seed = _orbitDynamicSeed;
  if (seed == null) return _orbitDark ? _darkPalette : _lightPalette;
  if (_orbitDark) {
    return _seededDark ??= _derivePalette(seed, dark: true);
  }
  return _seededLight ??= _derivePalette(seed, dark: false);
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

double _minContrast(Color foreground, List<Color> backgrounds) {
  var lowest = double.infinity;
  for (final background in backgrounds) {
    final ratio = _contrastRatio(foreground, background);
    if (ratio < lowest) lowest = ratio;
  }
  return lowest;
}

/// Steps HSL lightness in small increments until [foreground] clears
/// [minRatio] on every color in [backgrounds]. Darkens on light backgrounds
/// and lightens on dark ones. Deterministic for any input, and falls back to
/// pure black or white, which always clear AA on these canvases.
Color _ensureContrast(
  Color foreground,
  List<Color> backgrounds, {
  double minRatio = 4.5,
}) {
  if (_minContrast(foreground, backgrounds) >= minRatio) return foreground;
  var brightest = 0.0;
  for (final background in backgrounds) {
    final luminance = background.computeLuminance();
    if (luminance > brightest) brightest = luminance;
  }
  final lighten = brightest < 0.18;
  var hsl = HSLColor.fromColor(foreground.withAlpha(0xFF));
  for (var step = 0; step < 120; step++) {
    final next = (hsl.lightness + (lighten ? 0.01 : -0.01)).clamp(0.0, 1.0);
    hsl = hsl.withLightness(next);
    final candidate = hsl.toColor();
    if (_minContrast(candidate, backgrounds) >= minRatio) return candidate;
    if (next == 0.0 || next == 1.0) break;
  }
  return lighten ? Colors.white : Colors.black;
}

Color _mix(Color base, Color tint, double amount) =>
    Color.lerp(base, tint, amount)!.withAlpha(0xFF);

/// Builds a palette from a wallpaper seed. Surfaces take a light seed tint,
/// the dark canvas stays deep OLED, and every foreground pair is pushed
/// until it clears WCAG AA so arbitrary wallpapers never break contrast.
_OrbitPalette _derivePalette(Color seed, {required bool dark}) {
  final base = dark ? _darkPalette : _lightPalette;
  final scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: dark ? Brightness.dark : Brightness.light,
  );
  final darkScheme = dark
      ? scheme
      : ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark);
  // Light canvases take the tone-90 container so the calm canvas keeps its
  // brightness; dark canvases take a whisper of the tone-80 primary so the
  // OLED background stays near #080808.
  final tint = dark ? scheme.primary : scheme.primaryContainer;

  final background = _mix(base.background, tint, dark ? 0.02 : 0.18);
  final surface = _mix(base.surface, tint, dark ? 0.03 : 0.18);
  final surfaceRaised = _mix(base.surfaceRaised, tint, dark ? 0.035 : 0.10);
  final surfaces = [background, surface, surfaceRaised];
  final hairline = _mix(base.hairline, scheme.primary, 0.08);
  final textTint = scheme.primary;

  final accentSoft = dark
      ? _mix(surfaceRaised, scheme.primary, 0.16)
      : _mix(scheme.primaryContainer, surfaceRaised, 0.25);
  final accent = _ensureContrast(scheme.primary, [...surfaces, accentSoft]);
  final onAccent = _ensureContrast(scheme.onPrimary, [accent]);
  final toastBackground = _mix(base.toastBackground, textTint, 0.05);

  return _OrbitPalette(
    background: background,
    surface: surface,
    surfaceRaised: surfaceRaised,
    hairline: hairline,
    textPrimary:
        _ensureContrast(_mix(base.textPrimary, textTint, 0.06), surfaces),
    textSecondary:
        _ensureContrast(_mix(base.textSecondary, textTint, 0.10), surfaces),
    accent: accent,
    onAccent: onAccent,
    accentSoft: accentSoft,
    accentAlt: dark
        ? _mix(accent, Colors.black, 0.12)
        : _mix(accent, Colors.white, 0.22),
    accentEdge: dark ? accent : _mix(accent, Colors.white, 0.45),
    danger: _ensureContrast(base.danger, surfaces),
    success: _ensureContrast(base.success, surfaces),
    warning: _ensureContrast(base.warning, surfaces),
    heroStart: dark ? _mix(base.heroStart, textTint, 0.04) : surfaceRaised,
    heroMid: dark ? surfaceRaised : background,
    heroEnd: surface,
    heroBorder: hairline,
    toastBackground: toastBackground,
    toastForeground: _ensureContrast(base.toastForeground, [toastBackground]),
    toastAction: _ensureContrast(darkScheme.primary, [toastBackground]),
  );
}

/// Semantic colors. Light is the default; dark tokens use the same names.
abstract final class OrbitColors {
  static bool get isDark => _orbitDark;
  static _OrbitPalette get _p => _activePalette();

  /// Current wallpaper seed, or null for the default Orbit blue palette.
  static Color? get dynamicSeed => _orbitDynamicSeed;

  /// Same as [setOrbitDynamicSeed].
  static void setDynamicSeed(Color? seed) => setOrbitDynamicSeed(seed);

  static Color get background => _p.background;
  static Color get surface => _p.surface;
  static Color get surfaceRaised => _p.surfaceRaised;
  static Color get hairline => _p.hairline;
  static Color get textPrimary => _p.textPrimary;
  static Color get textSecondary => _p.textSecondary;
  static Color get accent => _p.accent;
  static Color get onAccent => _p.onAccent;
  static Color get accentSoft => _p.accentSoft;
  static Color get accentAlt => _p.accentAlt;
  static Color get accentEdge => _p.accentEdge;
  static Color get danger => _p.danger;
  static Color get success => _p.success;
  static Color get warning => _p.warning;
  static Color get heroStart => _p.heroStart;
  static Color get heroMid => _p.heroMid;
  static Color get heroEnd => _p.heroEnd;
  static Color get heroBorder => _p.heroBorder;
  static Color get toastBackground => _p.toastBackground;
  static Color get toastForeground => _p.toastForeground;
  static Color get toastAction => _p.toastAction;

  /// Flat blue accent for controls and progress fills. Kept as a gradient
  /// type so older callers stay compatible without adding color noise.
  static LinearGradient get accentGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent, accentAlt],
      );

  /// Quiet neutral surface for hero and status panels.
  static LinearGradient get heroGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [heroStart, heroEnd],
      );

  /// Raised content surface. Focus blocks stay flat, not tinted.
  static LinearGradient get cardGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [surfaceRaised, surfaceRaised],
      );

  static Color get glassTint => isDark ? surfaceRaised : Colors.white;
  static Color get glassBorder => isDark
      ? Colors.white.withOpacity(0.10)
      : const Color(0xFF101828).withOpacity(0.08);
  static Color get glassHighlight =>
      isDark ? Colors.white.withOpacity(0.16) : Colors.white.withOpacity(0.90);

  // Scoped true-OLED surfaces shared by Settings, Home, and the clean library
  // pages so cards blend calmly into the #000000 canvas while honoring dynamic
  // wallpaper colors when enabled.
  static Color get settingsBackground => isDark
      ? (dynamicSeed == null ? const Color(0xFF000000) : background)
      : background;
  static Color get settingsCard => isDark
      ? (dynamicSeed == null
          ? const Color(0xFF0D0E11)
          : Color.lerp(background, surface, 0.55)!)
      : surfaceRaised;
  static Color get settingsCardBorder =>
      isDark ? Colors.white.withOpacity(0.045) : hairline.withOpacity(0.75);
  static Color get settingsWell => isDark
      ? (dynamicSeed == null ? const Color(0xFF08090B) : background)
      : surface;
  static Color get settingsSegmentActive => isDark
      ? (dynamicSeed == null ? const Color(0xFF16181D) : surfaceRaised)
      : surfaceRaised;
  static Color get settingsSegmentBorder => isDark
      ? (dynamicSeed == null ? const Color(0xFF24272E) : hairline)
      : hairline;
  static Color get settingsDivider =>
      isDark ? Colors.white.withOpacity(0.055) : hairline.withOpacity(0.85);
  static Color get settingsCta => isDark
      ? (dynamicSeed == null ? const Color(0xFF2563EB) : accent)
      : accent;
  static Color get settingsCtaForeground =>
      isDark ? (dynamicSeed == null ? Colors.white : onAccent) : onAccent;
  static Color get settingsSubtleButton => isDark
      ? (dynamicSeed == null ? const Color(0xFF121418) : surface)
      : surfaceRaised;

  // Aliases kept so Home and bottom search dock always share the exact same
  // OLED surface values as Settings.
  static Color get homeCard => settingsCard;
  static Color get homeCardBorder => settingsCardBorder;
  static Color get homeCardIcon => settingsSubtleButton;
  static Color get homeCardDivider => settingsDivider;
  static Color get toastPill => isDark
      ? (dynamicSeed == null ? const Color(0xFF14161B) : surfaceRaised)
      : surfaceRaised;
  static Color get toastPillBorder =>
      isDark ? Colors.white.withOpacity(0.085) : hairline;

  // Semantic swatch and preview tokens so feature screens never hardcode hex.
  static const Color accentSwatchOrbitLight = Color(0xFF0B57D0);
  static const Color accentSwatchOrbitDark = Color(0xFF8BB8FF);
  static const Color accentSwatchForestLight = Color(0xFF0D6B4B);
  static const Color accentSwatchForestDark = Color(0xFF52D692);
  static const Color surfacePreviewLightInk = Color(0xFF17191E);
  static const Color surfacePreviewDarkCanvas = Color(0xFF060608);
  static const Color toastShadowLight = Color(0x14101828);
}

/// One UI radius ramp: 26 focus blocks, 18 inner controls, 12 tiles, 10 grid.
abstract final class OrbitRadii {
  static const small = 12.0;
  static const tile = 12.0;
  static const gridTile = 10.0;
  static const medium = 18.0;
  static const large = 26.0;
  static const dialog = 28.0;
  static const xl = 28.0;
  static const sheet = 28.0;
  static const toast = 16.0;
  static const nav = 32.0;
  static const full = 999.0;
}

/// Fixed dark chrome used over edge-to-edge media in either app theme.
abstract final class OrbitViewerColors {
  static const Color chrome = Color(0xFF16171A);
  static const Color menu = Color(0xFF1B1B1E);
  static const Color menuRaised = Color(0xFF242428);
  static const Color text = Color(0xFFFFFFFF);
  static const Color textMuted = Color(0xFFB8BBC2);
  static const Color accent = Color(0xFF9CC4FF);
  static const Color divider = Color(0x33FFFFFF);
  static const Color danger = Color(0xFFFF8A80);
}

abstract final class OrbitSpacing {
  static const one = 4.0;
  static const two = 8.0;
  static const three = 12.0;
  static const four = 16.0;
  static const five = 20.0;
  static const six = 24.0;
  static const eight = 32.0;
  static const twelve = 48.0;
  static const page = 16.0;
  static const row = 12.0;
  static const section = 20.0;
}

/// 180ms is the shared fade and press timing.
Duration orbitFade(BuildContext context) =>
    MediaQuery.of(context).disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 180);
