import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'media_detail_screen.dart';
import 'media_fix_screen.dart';
import 'media_providers.dart';
import 'media_widgets.dart';

/// The videos that could not be identified, waiting to be matched by hand.
class MediaReviewScreen extends ConsumerWidget {
  const MediaReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(mediaLibraryProvider).unmatched;
    return MediaSheetScaffold(
      title: context.l10n.mediaForReview,
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 18, bottom: 32),
        itemCount: files.length,
        itemBuilder: (context, index) {
          final item = files[index];
          return MediaTile(
            key: ValueKey('media-review-$index'),
            leading: const MediaBadge(Icons.help_outline_rounded),
            title: item.fileName,
            subtitle: item.caption.trim(),
            subtitleLines: 3,
            trailing: FixMatchButton(item: item),
            onTap: () => playMediaItem(context, ref, item),
          );
        },
      ),
    );
  }
}
