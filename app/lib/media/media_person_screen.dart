import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'media_detail_screen.dart';
import 'media_models.dart';
import 'media_providers.dart';
import 'media_widgets.dart';

/// The movies and shows one cast member appeared in.
class MediaPersonScreen extends ConsumerStatefulWidget {
  const MediaPersonScreen({super.key, required this.id, required this.name});

  final int id;
  final String name;

  @override
  ConsumerState<MediaPersonScreen> createState() => _MediaPersonScreenState();
}

class _MediaPersonScreenState extends ConsumerState<MediaPersonScreen> {
  late final Future<List<TitleInfo>> _titles = _load();

  Future<List<TitleInfo>> _load() async {
    final library = ref.read(mediaLibraryProvider);
    final titles =
        await library.tmdb?.personTitles(widget.id) ?? const <TitleInfo>[];
    titles.forEach(library.remember);
    return titles;
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(mediaLibraryProvider);
    final l10n = context.l10n;
    return MediaSheetScaffold(
      title: widget.name,
      child: FutureBuilder<List<TitleInfo>>(
        future: _titles,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final titles = snapshot.data ?? const <TitleInfo>[];
          if (titles.isEmpty) {
            return MediaEmpty(
              icon: snapshot.hasError
                  ? Icons.cloud_off_rounded
                  : Icons.person_search_rounded,
              message: snapshot.hasError
                  ? l10n.mediaOffline
                  : (library.hasToken
                      ? l10n.personNothing
                      : l10n.mediaNeedToken),
            );
          }
          return PosterGrid(
            titles: titles,
            library: library,
            onOpen: (title) => Navigator.of(context).push(
              mediaRoute<void>(MediaDetailScreen(titleKey: title.key)),
            ),
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 32),
          );
        },
      ),
    );
  }
}
