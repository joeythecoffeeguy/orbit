import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../l10n/l10n.dart';
import '../main.dart';
import '../music/music_widgets.dart';
import 'live_tv.dart';
import 'media_detail_screen.dart';
import 'media_library.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'media_widgets.dart';

/// Where a collection's titles come from.
enum CollectionKind { addon, series, studio, genre, list }

/// A row the user added to the Media page.
class MediaCollection {
  const MediaCollection({
    required this.id,
    required this.name,
    required this.kind,
    this.sourceId,
    this.catalogType,
    this.catalogId,
    this.tmdbId,
    this.media = MediaKind.movie,
  });

  final String id;
  final String name;
  final CollectionKind kind;

  /// The add-on and its list, for [CollectionKind.addon].
  final String? sourceId;
  final String? catalogType;
  final String? catalogId;

  /// The TMDB collection, company, genre or list.
  final int? tmdbId;
  final MediaKind media;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        if (sourceId != null) 'source': sourceId,
        if (catalogType != null) 'type': catalogType,
        if (catalogId != null) 'catalog': catalogId,
        if (tmdbId != null) 'tmdb': tmdbId,
        'media': media.name,
      };

  static MediaCollection fromJson(Map<String, dynamic> json) => MediaCollection(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        kind: CollectionKind.values.byName(json['kind'] as String),
        sourceId: json['source'] as String?,
        catalogType: json['type'] as String?,
        catalogId: json['catalog'] as String?,
        tmdbId: json['tmdb'] as int?,
        media: MediaKind.values.byName(json['media'] as String? ?? 'movie'),
      );
}

/// One poster of a collection: a TMDB title, or an add-on's entry that is
/// matched to one when opened.
typedef CollectionItem = ({TitleInfo? title, LiveChannel? entry});

/// The user's collections, in the order they show.
class MediaCollections extends ChangeNotifier {
  MediaCollections({
    required OrbitDatabase db,
    required MediaLibrary library,
    required LiveTv live,
  })  : _db = db,
        _library = library,
        _live = live;

  static const _setting = 'media.collections';

  final OrbitDatabase _db;
  final MediaLibrary _library;
  final LiveTv _live;
  final _all = <MediaCollection>[];
  final _items = <String, Future<List<CollectionItem>>>{};
  Future<void>? _loading;
  bool _disposed = false;

  List<MediaCollection> get all => List.unmodifiable(_all);

  Future<void> load() => _loading ??= () async {
        final raw = await _db.getSetting(_setting);
        if (raw != null) {
          try {
            for (final entry in jsonDecode(raw) as List) {
              _all.add(
                MediaCollection.fromJson(
                  (entry as Map).cast<String, dynamic>(),
                ),
              );
            }
          } on Object {
            // A damaged setting starts empty.
          }
        }
        if (!_disposed) notifyListeners();
      }();

  Future<void> _changed() async {
    if (!_disposed) notifyListeners();
    await _db.setSetting(
      _setting,
      jsonEncode([for (final c in _all) c.toJson()]),
    );
  }

  Future<void> add(MediaCollection collection) async {
    await load();
    _all.removeWhere((c) => c.id == collection.id);
    _all.add(collection);
    await _changed();
  }

  Future<void> remove(String id) async {
    _all.removeWhere((c) => c.id == id);
    _items.remove(id);
    await _changed();
  }

  Future<void> moveUp(String id) async {
    final at = _all.indexWhere((c) => c.id == id);
    if (at <= 0) return;
    _all.insert(at - 1, _all.removeAt(at));
    await _changed();
  }

  /// The posters of [collection], fetched once until [refresh].
  Future<List<CollectionItem>> items(
    MediaCollection collection, {
    bool refresh = false,
  }) {
    if (refresh) _items.remove(collection.id);
    return _items[collection.id] ??= _fetch(collection).catchError((Object _) {
      _items.remove(collection.id);
      return const <CollectionItem>[];
    });
  }

  Future<List<CollectionItem>> _fetch(MediaCollection collection) async {
    if (collection.kind == CollectionKind.addon) {
      await _live.load();
      final source = _live.sourceOf(collection.sourceId ?? '');
      final catalog = source?.titleCatalogs
          .where(
            (c) =>
                c.id == collection.catalogId &&
                c.type == collection.catalogType,
          )
          .firstOrNull;
      if (source == null || catalog == null) return const [];
      return [
        for (final entry in await _live.channels(source, catalog))
          (title: null, entry: entry),
      ];
    }
    final client = _library.tmdb;
    final id = collection.tmdbId;
    if (client == null || id == null) return const [];
    final titles = switch (collection.kind) {
      CollectionKind.series => await client.collectionParts(id),
      CollectionKind.studio => await client.discover(
          collection.media,
          company: id,
        ),
      CollectionKind.genre => await client.discover(
          collection.media,
          genre: id,
        ),
      _ => await client.list(id),
    };
    return [
      for (final title in titles)
        (title: (_library..remember(title)).titles[title.key], entry: null),
    ];
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final mediaCollectionsProvider = ChangeNotifierProvider<MediaCollections>(
  (ref) => MediaCollections(
    db: ref.watch(databaseProvider),
    library: ref.watch(mediaLibraryProvider),
    live: ref.watch(liveTvProvider),
  ),
);

/// A collection as a row of posters on the Media page.
class CollectionRow extends ConsumerWidget {
  const CollectionRow({
    super.key,
    required this.collection,
    required this.width,
  });

  final MediaCollection collection;
  final double width;

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    CollectionItem item,
  ) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final notFound = context.l10n.discoverNotFound;
    final entry = item.entry;
    final title = item.title ??
        (entry == null
            ? null
            : await ref.read(mediaLibraryProvider).resolveAddonTitle(
                  type: entry.type,
                  id: entry.id,
                  name: entry.name,
                ));
    if (title == null) {
      messenger.showSnackBar(SnackBar(content: Text(notFound)));
      return;
    }
    await navigator.push(mediaRoute(MediaDetailScreen(titleKey: title.key)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(mediaLibraryProvider);
    final theme = Theme.of(context);
    return FutureBuilder(
      future: ref.watch(mediaCollectionsProvider).items(collection),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <CollectionItem>[];
        if (items.isEmpty) return const SizedBox();
        return Column(
          key: ValueKey('collection-row-${collection.id}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MediaSectionTitle(collection.name),
            SizedBox(
              height: PosterCard.posterHeight(width) +
                  7 +
                  MediaQuery.textScalerOf(context).scale(44),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final title = item.title;
                  if (title != null) {
                    return PosterCard(
                      width: width,
                      title: title,
                      owned: library.owns(title.key),
                      watched: library.isTitleWatched(title.key),
                      onTap: () => _open(context, ref, item),
                    );
                  }
                  final entry = item.entry!;
                  final picture = entry.logo;
                  return InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => _open(context, ref, item),
                    child: SizedBox(
                      width: width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: SizedBox(
                              width: width,
                              height: PosterCard.posterHeight(width),
                              child: ColoredBox(
                                color: theme.colorScheme.surfaceContainerHigh,
                                child: picture == null
                                    ? const Icon(Icons.movie_rounded)
                                    : Image.network(
                                        picture,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(Icons.movie_rounded),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            entry.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The collections, with ways to add, order and remove them.
class MediaCollectionsScreen extends ConsumerStatefulWidget {
  const MediaCollectionsScreen({super.key});

  @override
  ConsumerState<MediaCollectionsScreen> createState() =>
      _MediaCollectionsScreenState();
}

class _MediaCollectionsScreenState
    extends ConsumerState<MediaCollectionsScreen> {
  CollectionKind _kind = CollectionKind.series;
  MediaKind _media = MediaKind.movie;
  List<({int id, String name})> _found = const [];
  bool _working = false;
  bool _searched = false;
  final _field = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(mediaCollectionsProvider).load());
    unawaited(ref.read(liveTvProvider).load());
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _pick(CollectionKind kind) {
    setState(() {
      _kind = kind;
      _found = const [];
      _searched = false;
      _field.clear();
    });
    if (kind == CollectionKind.genre) unawaited(_look(''));
  }

  /// Searches TMDB for series or studios, or lists its genres.
  Future<void> _look(String query) async {
    final client = ref.read(mediaLibraryProvider).tmdb;
    if (client == null) return;
    setState(() => _working = true);
    var found = const <({int id, String name})>[];
    try {
      found = switch (_kind) {
        CollectionKind.series => await client.searchCollections(query),
        CollectionKind.studio => await client.searchCompanies(query),
        _ => await client.genres(_media),
      };
    } on Object {
      // Shown as nothing found.
    }
    if (!mounted) return;
    setState(() {
      _working = false;
      _found = found;
      _searched = true;
    });
  }

  Future<void> _add(MediaCollection collection) async {
    await ref.read(mediaCollectionsProvider).add(collection);
    if (!mounted) return;
    setState(() {
      _found = const [];
      _searched = false;
      _field.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final collections = ref.watch(mediaCollectionsProvider);
    final live = ref.watch(liveTvProvider);
    final library = ref.watch(mediaLibraryProvider);
    final labels = {
      CollectionKind.series: l10n.collectionSeries,
      CollectionKind.studio: l10n.collectionStudio,
      CollectionKind.genre: l10n.collectionGenre,
      CollectionKind.list: l10n.collectionList,
      CollectionKind.addon: l10n.collectionAddon,
    };
    return MediaTheme(
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          Widget note(String text) => Padding(
                padding: const EdgeInsets.fromLTRB(30, 4, 30, 8),
                child: Text(
                  text,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              );
          return MediaSheetScaffold(
            title: l10n.collectionsTitle,
            busy: _working,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                MediaGroupLabel(l10n.collectionsYours),
                if (collections.all.isEmpty)
                  note(l10n.collectionsEmpty)
                else
                  MediaGroup(
                    children: [
                      for (final (index, collection) in collections.all.indexed)
                        MediaRow(
                          key: ValueKey('collection-$index'),
                          icon: Icons.view_carousel_rounded,
                          title: collection.name,
                          subtitle: labels[collection.kind],
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (index > 0)
                                IconButton(
                                  tooltip: l10n.collectionMoveUp,
                                  icon: const Icon(Icons.arrow_upward_rounded),
                                  onPressed: () =>
                                      collections.moveUp(collection.id),
                                ),
                              IconButton(
                                tooltip: l10n.mediaRemove,
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () =>
                                    collections.remove(collection.id),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                MediaGroupLabel(l10n.collectionAdd),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final kind in labels.keys)
                        MusicPillTab(
                          key: ValueKey('collection-kind-${kind.name}'),
                          label: labels[kind]!.toUpperCase(),
                          selected: kind == _kind,
                          onTap: () => _pick(kind),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (_kind != CollectionKind.addon && !library.hasToken)
                  note(l10n.mediaNeedToken)
                else if (_kind == CollectionKind.addon) ...[
                  for (final source in live.sources)
                    for (final catalog in source.titleCatalogs)
                      MediaTile(
                        leading: const MediaBadge(Icons.extension_rounded),
                        title: catalog.name,
                        subtitle: source.name,
                        trailing: const Icon(Icons.add_rounded),
                        onTap: () => _add(
                          MediaCollection(
                            id: 'addon:${source.id}:${catalog.type}:'
                                '${catalog.id}',
                            name: catalog.name,
                            kind: CollectionKind.addon,
                            sourceId: source.id,
                            catalogType: catalog.type,
                            catalogId: catalog.id,
                          ),
                        ),
                      ),
                  if (!live.sources.any((s) => s.titleCatalogs.isNotEmpty))
                    note(l10n.discoverEmpty),
                ] else if (_kind == CollectionKind.list)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MediaField(
                          key: const ValueKey('collection-list-id'),
                          controller: _field,
                          label: l10n.collectionListHint,
                        ),
                        const SizedBox(height: 12),
                        MediaPill(
                          key: const ValueKey('collection-list-add'),
                          icon: Icons.add_rounded,
                          label: l10n.liveAdd,
                          accent: true,
                          height: 60,
                          onPressed: () {
                            // A bare number, or the number in a list link.
                            final id = int.tryParse(
                              RegExp(r'(\d+)(?!.*\d)')
                                      .firstMatch(_field.text)
                                      ?.group(1) ??
                                  '',
                            );
                            if (id == null) return;
                            unawaited(
                              _add(
                                MediaCollection(
                                  id: 'list:$id',
                                  name: '${l10n.collectionList} $id',
                                  kind: CollectionKind.list,
                                  tmdbId: id,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (_kind != CollectionKind.series)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                      child: Row(
                        children: [
                          for (final media in MediaKind.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(
                                  media == MediaKind.movie
                                      ? l10n.mediaKindMovies
                                      : l10n.mediaSeries,
                                ),
                                selected: media == _media,
                                onSelected: (_) {
                                  setState(() => _media = media);
                                  if (_kind == CollectionKind.genre) {
                                    unawaited(_look(''));
                                  }
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (_kind != CollectionKind.genre)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                      child: MediaSearchField(
                        key: const ValueKey('collection-search'),
                        controller: _field,
                        hint: labels[_kind]!,
                        onSubmitted: (text) {
                          if (text.trim().isNotEmpty) {
                            unawaited(_look(text.trim()));
                          }
                        },
                      ),
                    ),
                  for (final (index, found) in _found.indexed)
                    MediaTile(
                      key: ValueKey('collection-found-$index'),
                      title: found.name,
                      trailing: const Icon(Icons.add_rounded),
                      onTap: () => _add(
                        MediaCollection(
                          id: '${_kind.name}:${_media.name}:${found.id}',
                          name: found.name,
                          kind: _kind,
                          tmdbId: found.id,
                          media: _kind == CollectionKind.series
                              ? MediaKind.movie
                              : _media,
                        ),
                      ),
                    ),
                  if (_searched && _found.isEmpty) note(l10n.liveNothing),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Who is watching: switch, add, rename, lock with a PIN, or remove.
class MediaProfilesScreen extends ConsumerWidget {
  const MediaProfilesScreen({super.key});

  Future<String?> _ask(
    BuildContext context,
    String title, {
    String initial = '',
    bool pin = false,
  }) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          key: const ValueKey('profile-input'),
          controller: controller,
          autofocus: true,
          obscureText: pin,
          keyboardType: pin ? TextInputType.number : TextInputType.name,
          maxLength: pin ? 8 : 24,
          onSubmitted: (text) => Navigator.of(context).pop(text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('profile-ok'),
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final library = ref.watch(mediaLibraryProvider);
    String nameOf(MediaProfile profile) =>
        profile.id == mainProfile ? l10n.profileMain : profile.name;
    return MediaTheme(
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          Future<void> choose(MediaProfile profile) async {
            final messenger = ScaffoldMessenger.of(context);
            if (profile.pin != null) {
              final pin = await _ask(context, l10n.profilePin, pin: true);
              if (pin == null) return;
              if (!library.checkProfilePin(profile.id, pin)) {
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.profileWrongPin)),
                );
                return;
              }
            }
            await library.switchProfile(profile.id);
          }

          return MediaSheetScaffold(
            title: l10n.profilesTitle,
            actions: [
              MusicRoundButton(
                key: const ValueKey('profile-add'),
                icon: Icons.person_add_alt_1_rounded,
                tooltip: l10n.profileAdd,
                onPressed: () async {
                  final name = await _ask(context, l10n.profileAdd);
                  if (name != null && name.isNotEmpty) {
                    await library.addProfile(name);
                  }
                },
              ),
            ],
            child: ListView(
              padding: const EdgeInsets.only(top: 14, bottom: 32),
              children: [
                MediaGroup(
                  note: l10n.profilesNote,
                  children: [
                    for (final (index, profile) in library.profiles.indexed)
                      MediaRow(
                        key: ValueKey('profile-$index'),
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: HSLColor.fromAHSL(
                            1,
                            (index * 67 % 360).toDouble(),
                            0.5,
                            0.45,
                          ).toColor(),
                          foregroundColor: Colors.white,
                          child: Text(
                            nameOf(profile)
                                    .characters
                                    .firstOrNull
                                    ?.toUpperCase() ??
                                '?',
                          ),
                        ),
                        title: nameOf(profile),
                        subtitle: [
                          if (profile.id == library.activeProfile)
                            l10n.profileWatching,
                          if (profile.pin != null) l10n.profileLocked,
                        ].join(' · '),
                        trailing: profile.id == mainProfile
                            ? (profile.id == library.activeProfile
                                ? Icon(Icons.check_rounded,
                                    color: scheme.primary)
                                : null)
                            : PopupMenuButton<String>(
                                key: ValueKey('profile-menu-$index'),
                                onSelected: (action) async {
                                  if (action == 'rename') {
                                    final name = await _ask(
                                      context,
                                      l10n.profileRename,
                                      initial: profile.name,
                                    );
                                    if (name != null && name.isNotEmpty) {
                                      await library.renameProfile(
                                          profile.id, name);
                                    }
                                  } else if (action == 'pin') {
                                    final pin = await _ask(
                                      context,
                                      l10n.profileSetPin,
                                      pin: true,
                                    );
                                    if (pin != null) {
                                      await library.setProfilePin(
                                          profile.id, pin);
                                    }
                                  } else {
                                    await library.removeProfile(profile.id);
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'rename',
                                    child: Text(l10n.profileRename),
                                  ),
                                  PopupMenuItem(
                                    value: 'pin',
                                    child: Text(l10n.profileSetPin),
                                  ),
                                  if (profile.id != library.activeProfile)
                                    PopupMenuItem(
                                      value: 'remove',
                                      child: Text(l10n.mediaRemove),
                                    ),
                                ],
                              ),
                        onTap: profile.id == library.activeProfile
                            ? null
                            : () => choose(profile),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
