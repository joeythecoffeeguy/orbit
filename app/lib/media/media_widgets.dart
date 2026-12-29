import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../music/music_models.dart';
import '../music/music_theme.dart';
import '../music/music_widgets.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'tmdb_client.dart';

/// Gives a Media screen PixelMusic's type and colours. With a
/// [posterPath], the colours follow that poster.
class MediaTheme extends StatelessWidget {
  const MediaTheme({super.key, required this.child, this.posterPath});

  final Widget child;
  final String? posterPath;

  @override
  Widget build(BuildContext context) {
    final url = tmdbImageUrl(posterPath, size: 'w154');
    return MusicTheme(
      cover: url == null ? null : Cover(url: url),
      child: child,
    );
  }
}

/// A route to another Media screen, in the same look.
MaterialPageRoute<T> mediaRoute<T>(Widget screen) => MaterialPageRoute<T>(
      builder: (_) => MediaTheme(child: screen),
    );

/// The tinted colour behind a Media screen's header.
Color mediaHeaderColor(ColorScheme scheme) => scheme.surface;

/// A Media screen below the home: a tinted header with a round back button
/// and a large title (or [header], such as a search field), over a rounded
/// sheet holding [child].
class MediaSheetScaffold extends StatelessWidget {
  const MediaSheetScaffold({
    super.key,
    required this.child,
    this.title,
    this.header,
    this.actions = const [],
    this.busy = false,
  });

  /// Round buttons at the end of the header.
  final List<Widget> actions;
  final String? title;
  final Widget? header;
  final Widget child;

  /// Shows a thin progress line under the header.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: mediaHeaderColor(scheme),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              child: Row(
                children: [
                  MusicRoundButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip:
                        MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: header ??
                        Text(
                          title ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: roundedSans(26, FontWeight.w700)
                              .copyWith(color: scheme.onSurface),
                        ),
                  ),
                  for (final action in actions) ...[
                    const SizedBox(width: 8),
                    action,
                  ],
                ],
              ),
            ),
            SizedBox(
              height: 2,
              child: busy ? const LinearProgressIndicator(minHeight: 2) : null,
            ),
            Expanded(
              child: Material(
                color: scheme.surface,
                clipBehavior: Clip.antiAlias,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(40)),
                ),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A text field drawn as a pill, for searching.
class MediaSearchField extends StatelessWidget {
  const MediaSearchField({
    super.key,
    required this.hint,
    required this.onSubmitted,
    this.onChanged,
    this.controller,
    this.autofocus = false,
  });

  final String hint;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      autofocus: autofocus,
      textInputAction: TextInputAction.search,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding: EdgeInsets.zero,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

/// A heading inside a Media sheet.
class MediaSectionTitle extends StatelessWidget {
  const MediaSectionTitle(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 10),
        child: Text(
          label,
          style: roundedSans(21, FontWeight.w800)
              .copyWith(color: Theme.of(context).colorScheme.onSurface),
        ),
      );
}

/// One row as a rounded tile, like a song in Music's lists.
class MediaTile extends StatelessWidget {
  const MediaTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.subtitleLines = 1,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final int subtitleLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Material(
        color: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)],
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: leading == null ? 8 : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Text(
                            subtitle!,
                            maxLines: subtitleLines,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ),
                if (trailing != null) trailing! else const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round coloured badge with an icon, leading a [MediaTile].
class MediaBadge extends StatelessWidget {
  const MediaBadge(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.primaryContainer,
        shape: const CircleBorder(),
      ),
      child: SizedBox.square(
        dimension: 44,
        child: Icon(icon, color: scheme.onPrimaryContainer),
      ),
    );
  }
}

/// Artwork from TMDB, or a calm block while it is missing.
class MediaArtwork extends StatelessWidget {
  const MediaArtwork({super.key, required this.path, this.size = 'w342'});

  final String? path;
  final String size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.movie_rounded, color: scheme.onSurfaceVariant),
      ),
    );
    final url = tmdbImageUrl(path, size: size);
    if (url == null) return placeholder;
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

/// Poster, name and year. A title that is not in the library is dimmed.
class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.title,
    required this.owned,
    required this.onTap,
    this.watched = false,
    this.width = 128,
  });

  /// Height of the poster for a card this wide.
  static double posterHeight(double width) => width * 1.47;

  final double width;
  final TitleInfo title;
  final bool owned;
  final bool watched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final l10n = context.l10n;
    final year = title.year?.toString() ?? '';
    return Semantics(
      button: true,
      label: owned ? title.name : '${title.name}, ${l10n.mediaNotAdded}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(
                  height: posterHeight(width),
                  width: width,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        opacity: owned ? 1 : 0.32,
                        child: MediaArtwork(path: title.posterPath),
                      ),
                      if (watched)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: WatchedDot(label: l10n.mediaWatched),
                        ),
                      if (!owned)
                        Positioned(
                          left: 8,
                          top: 8,
                          child: DecoratedBox(
                            decoration: const ShapeDecoration(
                              color: Colors.black54,
                              shape: StadiumBorder(),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              child: Text(
                                l10n.mediaNotAdded,
                                style: text.labelSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                title.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: owned ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
              Text(
                year,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The small green tick on something already watched.
class WatchedDot extends StatelessWidget {
  const WatchedDot({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        child: const DecoratedBox(
          decoration: ShapeDecoration(
            color: Color(0xFFB8F0C8),
            shape: CircleBorder(),
          ),
          child: Padding(
            padding: EdgeInsets.all(3),
            child:
                Icon(Icons.check_rounded, size: 18, color: Color(0xFF0B3A1C)),
          ),
        ),
      );
}

/// A large pill button with an icon and, when there is room, a label.
class MediaPill extends StatelessWidget {
  const MediaPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.accent = false,
    this.stacked = false,
    this.height = 84,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// The main action, in the tertiary colour as Music's play button.
  final bool accent;

  /// Icon above the label, for the narrow side pills.
  final bool stacked;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final background = accent ? scheme.primary : scheme.surfaceContainerHigh;
    final foreground = accent ? scheme.onPrimary : scheme.onSurface;
    final style = roundedSans(stacked ? 14 : 20, FontWeight.w800)
        .copyWith(color: foreground);
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: background,
        shape: StadiumBorder(
          side: accent
              ? BorderSide.none
              : BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: stacked
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: foreground, size: 26),
                        const SizedBox(height: 2),
                        text,
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: foreground, size: 30),
                        const SizedBox(width: 8),
                        Flexible(child: text),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Posters in a grid that fills the width.
class PosterGrid extends StatelessWidget {
  const PosterGrid({
    super.key,
    required this.titles,
    required this.library,
    required this.onOpen,
    required this.padding,
  });

  final List<TitleInfo> titles;
  final MediaLibrary library;
  final void Function(TitleInfo title) onOpen;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          const gap = 12.0;
          final inner = box.maxWidth - padding.horizontal;
          final columns = (inner / 130).floor().clamp(2, 8);
          final width = (inner - gap * (columns - 1)) / columns;
          return GridView.builder(
            padding: padding,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: gap,
              mainAxisSpacing: 14,
              mainAxisExtent: PosterCard.posterHeight(width) +
                  7 +
                  MediaQuery.textScalerOf(context).scale(44),
            ),
            itemCount: titles.length,
            itemBuilder: (_, index) => PosterCard(
              width: width,
              title: titles[index],
              owned: library.owns(titles[index].key),
              watched: library.isTitleWatched(titles[index].key),
              onTap: () => onOpen(titles[index]),
            ),
          );
        },
      );
}

/// A text field with rounded corners, for keys and numbers.
class MediaField extends StatelessWidget {
  const MediaField({
    super.key,
    required this.controller,
    required this.label,
    this.obscure = false,
    this.number = false,
  });

  final TextEditingController controller;
  final String label;
  final bool obscure;
  final bool number;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: number ? TextInputType.number : null,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: scheme.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: border(scheme.outlineVariant),
        enabledBorder: border(scheme.outlineVariant),
        focusedBorder: border(scheme.primary, 1.5),
      ),
    );
  }
}

/// A rounded panel inside a Media sheet.
class MediaCard extends StatelessWidget {
  const MediaCard({super.key, required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
        color: color ?? Theme.of(context).colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Padding(padding: const EdgeInsets.all(18), child: child),
      );
}

/// The code to type on a service's website, when signing in.
typedef MediaConnectCode = ({
  String code,
  String prompt,
  String openLabel,
  VoidCallback onOpen,
});

/// The page for one watch-history service: what it does and a form to
/// connect, the sign-in code, or its state with Sync and Disconnect. Its
/// keys are `<keys>-connect`, `-code`, `-sync`, `-disconnect`, `-message`.
class MediaConnectPage extends StatelessWidget {
  const MediaConnectPage({
    super.key,
    required this.keys,
    required this.name,
    required this.working,
    required this.connected,
    required this.connectedLabel,
    required this.how,
    required this.intro,
    required this.fields,
    required this.attribution,
    required this.onConnect,
    required this.onSync,
    required this.onDisconnect,
    this.code,
    this.message,
  });

  final String keys;
  final String name;
  final bool working;
  final bool connected;
  final String connectedLabel;
  final String how;
  final String intro;
  final List<Widget> fields;
  final String attribution;
  final VoidCallback onConnect;
  final VoidCallback onSync;
  final VoidCallback onDisconnect;
  final MediaConnectCode? code;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final quiet =
        theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final code = this.code;
    const gap = SizedBox(height: 14);
    return MediaSheetScaffold(
      title: name,
      busy: working,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 32),
        children: [
          if (connected) ...[
            MediaCard(
              child: Row(
                children: [
                  const MediaBadge(Icons.check_rounded),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          connectedLabel,
                          style: roundedSans(20, FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(how, style: quiet),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            gap,
            MediaPill(
              key: ValueKey('$keys-sync'),
              icon: Icons.sync_rounded,
              label: l10n.simklSyncNow,
              accent: true,
              height: 64,
              onPressed: working ? null : onSync,
            ),
            const SizedBox(height: 6),
            TextButton(
              key: ValueKey('$keys-disconnect'),
              onPressed: onDisconnect,
              child: Text(l10n.simklDisconnect),
            ),
          ] else if (code != null) ...[
            MediaCard(
              child: Column(
                children: [
                  Text(code.prompt, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  SelectableText(
                    code.code,
                    key: ValueKey('$keys-code'),
                    textAlign: TextAlign.center,
                    style: roundedSans(40, FontWeight.w800)
                        .copyWith(color: scheme.primary, letterSpacing: 4),
                  ),
                ],
              ),
            ),
            gap,
            MediaPill(
              icon: Icons.open_in_new_rounded,
              label: code.openLabel,
              height: 64,
              onPressed: code.onOpen,
            ),
          ] else ...[
            MediaCard(child: Text(intro, style: theme.textTheme.bodyMedium)),
            for (final field in fields) ...[gap, field],
            gap,
            MediaPill(
              key: ValueKey('$keys-connect'),
              icon: Icons.link_rounded,
              label: l10n.simklConnect,
              accent: true,
              height: 64,
              onPressed: working ? null : onConnect,
            ),
          ],
          if (message != null) ...[
            gap,
            MediaCard(
              color: scheme.secondaryContainer,
              child: Text(
                message!,
                key: ValueKey('$keys-message'),
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSecondaryContainer),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(attribution, style: quiet),
          ),
        ],
      ),
    );
  }
}

/// A small rounded label for a fact about a title.
class MediaChip extends StatelessWidget {
  const MediaChip(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: theme.colorScheme.onSurface.withOpacity(0.11),
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Ticks or unticks one movie or episode.
class WatchedButton extends ConsumerWidget {
  const WatchedButton({super.key, required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(mediaLibraryProvider);
    final watched = library.isWatched(item);
    final l10n = context.l10n;
    return IconButton(
      tooltip: watched ? l10n.mediaMarkUnwatched : l10n.mediaMarkWatched,
      icon: Icon(
        watched
            ? Icons.check_circle_rounded
            : Icons.check_circle_outline_rounded,
        color: watched ? const Color(0xFFB8F0C8) : null,
      ),
      onPressed: () => library.setWatched(item, !watched),
    );
  }
}

String formatRemaining(AppLocalizations l10n, int milliseconds) {
  final minutes = (milliseconds / 60000).ceil();
  return l10n.mediaTimeLeft(
    minutes >= 60
        ? '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m'
        : '${minutes}m',
  );
}

/// A small heading above a [MediaGroup] on a settings page.
class MediaGroupLabel extends StatelessWidget {
  const MediaGroupLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(30, 22, 30, 8),
        child: Text(
          label.toUpperCase(),
          style: roundedSans(12, FontWeight.w700).copyWith(
            letterSpacing: 0.8,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
}

/// Rows of a settings page as one card, with a hairline between rows.
class MediaGroup extends StatelessWidget {
  const MediaGroup({super.key, required this.children, this.note});

  final List<Widget> children;

  /// Small print under the card.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: scheme.surfaceContainerHigh,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 16,
                      endIndent: 16,
                      color: scheme.outlineVariant,
                    ),
                  child,
                ],
              ],
            ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                note!,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

/// One row of a [MediaGroup]: an icon, a label, and on the right a value,
/// a control, or an arrow when it opens something.
class MediaRow extends StatelessWidget {
  const MediaRow({
    super.key,
    required this.title,
    this.icon,
    this.leading,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
  });

  final String title;
  final IconData? icon;

  /// Drawn in place of [icon], for a picture or an avatar.
  final Widget? leading;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 14),
              ] else if (icon != null) ...[
                Icon(icon, size: 22, color: scheme.primary),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: roundedSans(15, FontWeight.w600)
                          .copyWith(color: scheme.onSurface),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          style:
                              theme.textTheme.bodySmall?.copyWith(color: muted),
                        ),
                      ),
                  ],
                ),
              ),
              if (value != null)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Text(
                      value!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ),
                ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: trailing,
                )
              else if (onTap != null)
                Icon(Icons.chevron_right_rounded, color: muted)
              else
                const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}

/// A [MediaRow] with a switch.
class MediaSwitchRow extends StatelessWidget {
  const MediaSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.icon,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: MediaRow(
          title: title,
          subtitle: subtitle,
          icon: icon,
          onTap: () => onChanged(!value),
          trailing: Switch(value: value, onChanged: onChanged),
        ),
      );
}

/// A [MediaRow] whose value is stepped back and forth. Its buttons are
/// keyed `<id>-less` and `<id>-more`, its value `<id>-value`.
class MediaStepRow extends StatelessWidget {
  const MediaStepRow({
    super.key,
    required this.id,
    required this.title,
    required this.value,
    required this.onStep,
    this.icon,
  });

  final String id;
  final String title;
  final String value;
  final IconData? icon;
  final void Function(int by) onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    Widget button(String end, IconData glyph, String tip, int by) => IconButton(
          key: ValueKey('$id-$end'),
          tooltip: tip,
          visualDensity: VisualDensity.compact,
          icon: Icon(glyph, size: 20),
          onPressed: () => onStep(by),
        );
    return MediaRow(
      title: title,
      icon: icon,
      trailing: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            button(
              'less',
              Icons.chevron_left_rounded,
              l10n.mediaStepLess(title),
              -1,
            ),
            SizedBox(
              width: 74,
              child: Text(
                value,
                key: ValueKey('$id-value'),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: roundedSans(13, FontWeight.w600)
                    .copyWith(color: scheme.onSurface),
              ),
            ),
            button(
              'more',
              Icons.chevron_right_rounded,
              l10n.mediaStepMore(title),
              1,
            ),
          ],
        ),
      ),
    );
  }
}

/// A file size for people: gigabytes once it is that large.
String mediaSize(int bytes) {
  const gb = 1024 * 1024 * 1024;
  if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
  if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).round()} MB';
  return '${(bytes / 1024).ceil()} KB';
}

/// What a page shows when it has nothing to list: an icon, a line saying
/// why, and where it helps a button for the way out.
class MediaEmpty extends StatelessWidget {
  const MediaEmpty({
    super.key,
    required this.icon,
    required this.message,
    this.messageKey,
    this.actionKey,
    this.actionIcon,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final Key? messageKey;
  final Key? actionKey;
  final IconData? actionIcon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(36, 28, 36, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: SizedBox.square(
                dimension: 76,
                child: Icon(icon, size: 34, color: scheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 18),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                message,
                key: messageKey,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
              ),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 22),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: MediaPill(
                  key: actionKey,
                  icon: actionIcon ?? Icons.add_rounded,
                  label: actionLabel!,
                  accent: true,
                  height: 54,
                  onPressed: onAction,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A small pill for choosing a list, a group or a genre.
class MediaChoice extends StatelessWidget {
  const MediaChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.quiet = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Second-level choices are drawn lighter than the lists above them.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = selected
        ? (quiet ? scheme.secondaryContainer : scheme.primaryContainer)
        : scheme.onSurface.withOpacity(quiet ? 0.06 : 0.11);
    final foreground = selected
        ? (quiet ? scheme.onSecondaryContainer : scheme.onPrimaryContainer)
        : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: background,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style:
                  roundedSans(14, FontWeight.w700).copyWith(color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}

/// One place in [MediaFloatingNav].
class MediaNavItem {
  const MediaNavItem({
    required this.id,
    required this.icon,
    required this.label,
    this.avatar,
  });

  final String id;
  final IconData icon;
  final String label;

  /// A letter drawn in a coloured circle in place of the icon.
  final String? avatar;
}

/// How much room pages leave at the bottom for [MediaFloatingNav].
const mediaNavRoom = 104.0;

/// The pill of sections floating over the bottom of a page.
class MediaFloatingNav extends StatelessWidget {
  const MediaFloatingNav({
    super.key,
    required this.items,
    required this.selected,
    required this.onTap,
  });

  final List<MediaNavItem> items;
  final String? selected;
  final void Function(String id) onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh.withOpacity(0.96),
                borderRadius: BorderRadius.circular(34),
                border: Border.all(color: scheme.outlineVariant),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 24,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(
                  children: [
                    for (final item in items)
                      Expanded(
                        child: _NavButton(
                          key: ValueKey(item.id),
                          item: item,
                          selected: item.id == selected,
                          onTap: () => onTap(item.id),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final MediaNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    final avatar = item.avatar;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: Material(
        color:
            selected ? scheme.onSurface.withOpacity(0.14) : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (avatar != null)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [scheme.primary, scheme.tertiary],
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: 24,
                      child: Center(
                        child: Text(
                          avatar,
                          style: roundedSans(12, FontWeight.w800)
                              .copyWith(color: scheme.onPrimary),
                        ),
                      ),
                    ),
                  )
                else
                  Icon(item.icon, size: 24, color: color),
                const SizedBox(height: 2),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      roundedSans(11, FontWeight.w600).copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A boxed label with a small arrow that opens a list of choices.
class MediaDrop extends StatelessWidget {
  const MediaDrop({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.keyboard_arrow_down_rounded,
  });

  final String label;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 8, 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: roundedSans(14, FontWeight.w600)
                      .copyWith(color: scheme.onSurface),
                ),
                const SizedBox(width: 4),
                Icon(icon, size: 20, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A bottom sheet of choices with the current one ticked. Completes with
/// the choice, or null when the sheet is dismissed.
Future<T?> showMediaChoice<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required T selected,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: scheme.surfaceContainerHigh,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (sheet) => Theme(
      data: theme,
      child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Text(
                title,
                style: roundedSans(19, FontWeight.w700)
                    .copyWith(color: scheme.onSurface),
              ),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            const SizedBox(height: 6),
            for (final (index, (value, label)) in options.indexed)
              Material(
                key: ValueKey('choice-$index'),
                color: value == selected
                    ? scheme.onSurface.withOpacity(0.1)
                    : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(sheet).pop(value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: roundedSans(
                              16,
                              value == selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ).copyWith(color: scheme.onSurface),
                          ),
                        ),
                        if (value == selected)
                          Icon(Icons.check_rounded, color: scheme.onSurface),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// What one page of [MediaHero] shows.
class MediaHeroItem {
  const MediaHeroItem({
    required this.art,
    required this.tag,
    required this.title,
    required this.meta,
    required this.onPlay,
    required this.secondIcon,
    required this.secondLabel,
    required this.onSecond,
    this.detail = '',
    this.onOpen,
  });

  final Widget art;
  final String tag;
  final String title;
  final String meta;
  final String detail;
  final VoidCallback onPlay;
  final IconData secondIcon;
  final String secondLabel;
  final VoidCallback onSecond;
  final VoidCallback? onOpen;
}

/// The banner at the top of a home page: artwork fading into the page,
/// a large title, two buttons, and dots for the other pages.
class MediaHero extends StatefulWidget {
  const MediaHero({
    super.key,
    required this.items,
    required this.playLabel,
    this.height = 470,
  });

  final List<MediaHeroItem> items;
  final String playLabel;
  final double height;

  @override
  State<MediaHero> createState() => _MediaHeroState();
}

class _MediaHeroState extends State<MediaHero> {
  final _pages = PageController();
  var _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = widget.items.length;
    final page = _page.clamp(0, count - 1);
    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: count,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, index) {
              final item = widget.items[index];
              return Stack(
                fit: StackFit.expand,
                children: [
                  item.art,
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withOpacity(0.35),
                          Colors.transparent,
                          scheme.surface.withOpacity(0.85),
                          scheme.surface,
                        ],
                        stops: const [0, 0.3, 0.8, 1],
                      ),
                    ),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: InkWell(onTap: item.onOpen),
                  ),
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 30,
                    child: Column(
                      children: [
                        Text(
                          item.tag.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: roundedSans(11, FontWeight.w700, spacing: 1.6)
                              .copyWith(color: scheme.primary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.title.toUpperCase(),
                          key: ValueKey('hero-title-$index'),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: roundedSans(
                            item.title.length > 18 ? 30 : 40,
                            FontWeight.w800,
                            height: 1,
                            spacing: 1.2,
                          ).copyWith(color: scheme.onSurface),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          item.meta,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: roundedSans(15, FontWeight.w600)
                              .copyWith(color: scheme.onSurface),
                        ),
                        if (item.detail.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.detail,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: roundedSans(13, FontWeight.w600)
                                .copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: MediaPill(
                                key: ValueKey('hero-play-$index'),
                                icon: Icons.play_arrow_rounded,
                                label: widget.playLabel,
                                accent: true,
                                height: 46,
                                onPressed: item.onPlay,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: MediaPill(
                                key: ValueKey('hero-second-$index'),
                                icon: item.secondIcon,
                                label: item.secondLabel,
                                height: 46,
                                onPressed: item.onSecond,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          if (count > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 8,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var dot = 0; dot < count; dot++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: dot == page ? 24 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: dot == page
                              ? scheme.onSurface
                              : scheme.onSurface.withOpacity(0.35),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
