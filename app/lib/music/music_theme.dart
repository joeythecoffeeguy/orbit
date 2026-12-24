// The look of the Music screens is ported from PixelMusic
// (https://github.com/ianshulyadav/PixelMusic), which is licensed under the
// GNU General Public License v3.0. See docs/THIRD_PARTY_NOTICES.md.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'music_metadata.dart';
import 'music_models.dart';

const _family = 'GoogleSansFlex';

/// PixelMusic's rounded sans: Google Sans Flex with its roundness axis full.
TextStyle roundedSans(
  double size,
  FontWeight weight, {
  double spacing = 0,
  double? height,
}) =>
    TextStyle(
      fontFamily: _family,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: height,
      fontVariations: [
        FontVariation('wght', weight.value.toDouble()),
        const FontVariation('ROND', 100),
      ],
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

/// PixelMusic's default purple, used until a cover gives its own colours.
const musicSeed = Color(0xFF6C4FF5);

final _schemes = <Brightness, ColorScheme>{};

ColorScheme musicScheme(Brightness brightness) => _schemes[brightness] ??=
    ColorScheme.fromSeed(seedColor: musicSeed, brightness: brightness);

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

/// Gives everything below it PixelMusic's type and colours. With a
/// [cover], the colours follow that picture.
class MusicTheme extends ConsumerWidget {
  const MusicTheme({super.key, required this.child, this.cover});

  final Widget child;
  final Cover? cover;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outer = Theme.of(context);
    final brightness = outer.brightness;
    final id = cover;
    final fromCover = id == null || id.isEmpty
        ? null
        : ref.watch(albumSchemeProvider((id, brightness))).valueOrNull;
    final scheme = fromCover ?? musicScheme(brightness);
    return AnimatedTheme(
      duration: const Duration(milliseconds: 400),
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
