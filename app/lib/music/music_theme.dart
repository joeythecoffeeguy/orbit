// The layout of the Music screens is ported from PixelMusic
// (https://github.com/ianshulyadav/PixelMusic), which is licensed under the
// GNU General Public License v3.0. See docs/THIRD_PARTY_NOTICES.md.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/theme.dart';
import '../ui/tokens.dart';
import 'music_metadata.dart';
import 'music_models.dart';

/// The type of the Music and Media screens: the app's own sans. (The name is
/// kept from PixelMusic's rounded sans, which these screens began with.)
TextStyle roundedSans(
  double size,
  FontWeight weight, {
  double spacing = 0,
  double? height,
}) =>
    TextStyle(
      fontFamily: orbitFontFamily,
      fontFamilyFallback: orbitFontFallback,
      fontSize: size,
      fontWeight: weight.value > 700 ? FontWeight.w700 : weight,
      letterSpacing: spacing.clamp(-0.5, 0.5),
      height: height,
    );

final musicTextTheme = TextTheme(
  displayLarge: roundedSans(48, FontWeight.w700),
  displayMedium: roundedSans(36, FontWeight.w700),
  displaySmall: roundedSans(30, FontWeight.w400),
  headlineLarge: roundedSans(32, FontWeight.w600),
  headlineMedium: roundedSans(28, FontWeight.w600),
  headlineSmall: roundedSans(24, FontWeight.w600),
  titleLarge: roundedSans(22, FontWeight.w400),
  titleMedium: roundedSans(18, FontWeight.w500, spacing: 0.15),
  titleSmall: roundedSans(14, FontWeight.w500, spacing: 0.1),
  bodyLarge: roundedSans(16, FontWeight.w400, spacing: 0.5),
  bodyMedium: roundedSans(14, FontWeight.w400, spacing: 0.25),
  bodySmall: roundedSans(12, FontWeight.w400, spacing: 0.4),
  labelLarge: roundedSans(16, FontWeight.w500, spacing: 0.1),
  labelMedium: roundedSans(14, FontWeight.w500, spacing: 0.5),
  labelSmall: roundedSans(11, FontWeight.w500, spacing: 0.5),
);

/// The app's own colours as a Material scheme, so Music and Media sit on the
/// same black (or light) surfaces, cards and accent as the Library.
ColorScheme musicScheme(Brightness brightness) {
  final card = OrbitColors.settingsCard;
  final accent = OrbitColors.accent;
  return ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
    surface: OrbitColors.settingsBackground,
    onSurface: OrbitColors.textPrimary,
    onSurfaceVariant: OrbitColors.textSecondary,
    surfaceContainerLowest: OrbitColors.settingsBackground,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: OrbitColors.settingsSegmentActive,
    surfaceContainerHighest: OrbitColors.surfaceRaised,
    primary: accent,
    onPrimary: OrbitColors.onAccent,
    primaryContainer: OrbitColors.accentSoft,
    onPrimaryContainer: OrbitColors.isDark ? accent : OrbitColors.textPrimary,
    secondary: accent,
    onSecondary: OrbitColors.onAccent,
    secondaryContainer: OrbitColors.settingsSegmentActive,
    onSecondaryContainer: OrbitColors.textPrimary,
    tertiary: accent,
    onTertiary: OrbitColors.onAccent,
    tertiaryContainer: OrbitColors.accentSoft,
    onTertiaryContainer: OrbitColors.isDark ? accent : OrbitColors.textPrimary,
    tertiaryFixedDim: accent,
    onTertiaryFixed: OrbitColors.onAccent,
    error: OrbitColors.danger,
    outline: OrbitColors.settingsSegmentBorder,
    outlineVariant: OrbitColors.settingsSegmentBorder,
  );
}

/// Works out a colour scheme from an album cover; null when there is none.
typedef PaletteLoader = Future<ColorScheme?> Function(
  Cover cover,
  Brightness brightness,
);

Future<ColorScheme?> _fromCover(Cover cover, Brightness brightness) async {
  final file = cover.file;
  final id = cover.albumId;
  final url = cover.url ?? (id == null ? null : coverUrl(id));
  if (file == null && url == null) return null;
  try {
    return await ColorScheme.fromImageProvider(
      provider: file != null
          ? ResizeImage(FileImage(File(file)), width: 112)
          : NetworkImage(url!) as ImageProvider,
      brightness: brightness,
    );
  } on Object {
    return null;
  }
}

/// Replaced in tests, where no cover can be fetched.
final musicPaletteLoaderProvider = Provider<PaletteLoader>((ref) => _fromCover);

/// The colours of one album's cover, worked out once and kept.
final albumSchemeProvider =
    FutureProvider.family<ColorScheme?, (Cover, Brightness)>(
  (ref, key) => ref.watch(musicPaletteLoaderProvider)(key.$1, key.$2),
);

/// Gives everything below it the app's type and colours. [cover] is kept for
/// callers; the colours no longer follow it.
class MusicTheme extends StatelessWidget {
  const MusicTheme({super.key, required this.child, this.cover});

  final Widget child;
  final Cover? cover;

  @override
  Widget build(BuildContext context) {
    final outer = Theme.of(context);
    final scheme = musicScheme(outer.brightness);
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: scheme.surface,
        textTheme: musicTextTheme.apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        ),
        splashFactory: outer.splashFactory,
        pageTransitionsTheme: outer.pageTransitionsTheme,
      ),
      child: child,
    );
  }
}
