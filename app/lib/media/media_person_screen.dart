import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../ui/tokens.dart';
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: FutureBuilder<List<TitleInfo>>(
        future: _titles,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final titles = snapshot.data ?? const <TitleInfo>[];
          if (titles.isEmpty) {
            return Center(
              child: Text(
                snapshot.hasError ? l10n.mediaOffline : l10n.mediaNoResults,
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(OrbitSpacing.page),
            child: Wrap(
              spacing: OrbitSpacing.three,
              runSpacing: OrbitSpacing.four,
              children: [
                for (final title in titles)
                  PosterCard(
                    title: title,
                    owned: library.owns(title.key),
                    watched: library.isTitleWatched(title.key),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MediaDetailScreen(titleKey: title.key),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
