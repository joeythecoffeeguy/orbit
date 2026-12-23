import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'media_detail_screen.dart';
import 'media_fix_screen.dart';
import 'media_providers.dart';

/// The videos that could not be identified, waiting to be matched by hand.
class MediaReviewScreen extends ConsumerWidget {
  const MediaReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(mediaLibraryProvider).unmatched;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.mediaForReview)),
      body: ListView.builder(
        itemCount: files.length,
        itemBuilder: (context, index) {
          final item = files[index];
          final caption = item.caption.trim();
          return ListTile(
            title: Text(item.fileName),
            subtitle: caption.isEmpty
                ? null
                : Text(caption, maxLines: 3, overflow: TextOverflow.ellipsis),
            trailing: FixMatchButton(item: item),
            onTap: () => playMediaItem(context, ref, item),
          );
        },
      ),
    );
  }
}
