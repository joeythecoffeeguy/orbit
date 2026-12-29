import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../ui/clean_surfaces.dart';
import '../ui/components.dart';
import '../ui/orbit_icons.dart';
import '../ui/theme.dart';
import '../ui/tokens.dart';
import 'library_view_store.dart';

/// Shared brand lockup used at the top of the wide sidebar and mobile drawer.
class LibraryNavHeader extends StatelessWidget {
  const LibraryNavHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onClose,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 0, 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: OrbitColors.accentSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: OrbitColors.accent.withOpacity(0.28),
              ),
            ),
            alignment: Alignment.center,
            child: OrbitIcon(
              OrbitGlyph.lock,
              size: 19,
              color: OrbitColors.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: OrbitColors.textPrimary,
                    height: 1.15,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: orbitTabularStyle(
                      theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: OrbitColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onClose != null) ...[
            const SizedBox(width: 6),
            CleanCircleButton(
              glyph: OrbitGlyph.close,
              tooltip: context.l10n.actionCancel,
              size: 36,
              iconSize: 17,
              onPressed: onClose,
            ),
          ],
        ],
      ),
    );
  }
}

/// Primary or tonal quick-action tile used in the sidebar/drawer top row.
class LibraryNavActionTile extends StatelessWidget {
  const LibraryNavActionTile({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final OrbitGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final bg = primary ? OrbitColors.settingsCta : OrbitColors.settingsCard;
    final fg =
        primary ? OrbitColors.settingsCtaForeground : OrbitColors.textPrimary;
    final border =
        primary ? Colors.transparent : OrbitColors.settingsCardBorder;
    return Material(
      color: bg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
      child: OrbitPressable(
        includeSemantics: false,
        scale: 0.96,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OrbitIcon(glyph, size: 18, color: fg),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: fg,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Quiet section heading aligned with the card edges inside the sidebar/drawer.
class LibraryNavSectionLabel extends StatelessWidget {
  const LibraryNavSectionLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: OrbitColors.textSecondary,
            ),
      ),
    );
  }
}

/// Grouped navigation row with a tonal rounded icon badge and subtle chevron.
class LibraryNavRow extends StatelessWidget {
  const LibraryNavRow({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.trailingText,
    this.selected = false,
    this.showChevron = false,
  });

  final OrbitGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final String? trailingText;
  final bool selected;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? OrbitColors.accent : OrbitColors.textPrimary;
    final badgeBg = selected
        ? OrbitColors.accent.withOpacity(OrbitColors.isDark ? 0.16 : 0.11)
        : OrbitColors.settingsSubtleButton;
    final badgeBorder = selected
        ? OrbitColors.accent.withOpacity(0.28)
        : OrbitColors.settingsCardBorder;
    return Material(
      color: selected
          ? OrbitColors.accent.withOpacity(OrbitColors.isDark ? 0.08 : 0.06)
          : Colors.transparent,
      child: OrbitPressable(
        includeSemantics: false,
        scale: 0.98,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: badgeBorder),
                  ),
                  alignment: Alignment.center,
                  child: OrbitIcon(glyph, size: 17, color: fg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontSize: 14.5,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: fg,
                        ),
                  ),
                ),
                if (trailingText != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    trailingText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: orbitTabularStyle(
                      Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            color: OrbitColors.textSecondary,
                          ),
                    ),
                  ),
                ],
                if (showChevron) ...[
                  const SizedBox(width: 4),
                  OrbitIcon(
                    OrbitGlyph.chevronRight,
                    size: 16,
                    color: OrbitColors.textSecondary.withOpacity(0.65),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared Collections card used by both the wide sidebar and mobile drawer.
class LibraryNavCollectionsCard extends StatelessWidget {
  const LibraryNavCollectionsCard({
    super.key,
    this.categoriesKey,
    this.onOpenCategories,
    this.categoriesSelected = false,
    required this.foldersKey,
    this.onOpenFolders,
    this.foldersSelected = false,
    required this.favoritesKey,
    required this.onOpenFavorites,
    required this.hiddenKey,
    required this.onOpenHidden,
    required this.tagsKey,
    required this.onOpenTags,
    required this.trashKey,
    this.onOpenTrash,
    this.showChevron = false,
  });

  final Key? categoriesKey;
  final VoidCallback? onOpenCategories;
  final bool categoriesSelected;
  final Key foldersKey;
  final VoidCallback? onOpenFolders;
  final bool foldersSelected;
  final Key favoritesKey;
  final VoidCallback onOpenFavorites;
  final Key hiddenKey;
  final VoidCallback onOpenHidden;
  final Key tagsKey;
  final VoidCallback onOpenTags;
  final Key trashKey;
  final VoidCallback? onOpenTrash;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CleanGroupCard(
      children: [
        if (categoriesKey != null && onOpenCategories != null)
          LibraryNavRow(
            key: categoriesKey,
            glyph: OrbitGlyph.grid,
            label: l10n.sidebarCategories,
            selected: categoriesSelected,
            showChevron: showChevron,
            onTap: onOpenCategories!,
          ),
        if (onOpenFolders != null)
          LibraryNavRow(
            key: foldersKey,
            glyph: OrbitGlyph.folder,
            label: l10n.homeFoldersTitle,
            selected: foldersSelected,
            showChevron: showChevron,
            onTap: onOpenFolders!,
          ),
        LibraryNavRow(
          key: favoritesKey,
          glyph: OrbitGlyph.star,
          label: l10n.favoritesTitle,
          showChevron: showChevron,
          onTap: onOpenFavorites,
        ),
        LibraryNavRow(
          key: hiddenKey,
          glyph: OrbitGlyph.archive,
          label: l10n.hiddenItemsTitle,
          showChevron: showChevron,
          onTap: onOpenHidden,
        ),
        LibraryNavRow(
          key: tagsKey,
          glyph: OrbitGlyph.tag,
          label: l10n.ocrTagsLabel,
          showChevron: showChevron,
          onTap: onOpenTags,
        ),
        if (onOpenTrash != null)
          LibraryNavRow(
            key: trashKey,
            glyph: OrbitGlyph.trash,
            label: l10n.settingsTrashTitle,
            showChevron: showChevron,
            onTap: onOpenTrash!,
          ),
      ],
    );
  }
}

/// Media, Live TV and Music, at the top of the sidebar and the drawer.
class LibraryNavMediaCard extends StatelessWidget {
  const LibraryNavMediaCard({
    super.key,
    required this.keyPrefix,
    required this.onOpenMedia,
    required this.onOpenLiveTv,
    required this.onOpenMusic,
  });

  final String keyPrefix;
  final VoidCallback onOpenMedia;
  final VoidCallback onOpenLiveTv;
  final VoidCallback onOpenMusic;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CleanGroupCard(
      children: [
        LibraryNavRow(
          key: ValueKey('${keyPrefix}media'),
          glyph: OrbitGlyph.play,
          label: l10n.tabMedia,
          selected: true,
          showChevron: true,
          onTap: onOpenMedia,
        ),
        LibraryNavRow(
          key: ValueKey('${keyPrefix}live'),
          glyph: OrbitGlyph.movie,
          label: l10n.liveTitle,
          showChevron: true,
          onTap: onOpenLiveTv,
        ),
        LibraryNavRow(
          key: ValueKey('${keyPrefix}music'),
          glyph: OrbitGlyph.musicNote,
          label: l10n.musicTitle,
          showChevron: true,
          onTap: onOpenMusic,
        ),
      ],
    );
  }
}

/// Shared Utilities card used by both the wide sidebar and mobile drawer.
class LibraryNavUtilitiesCard extends StatelessWidget {
  const LibraryNavUtilitiesCard({
    super.key,
    this.rewindKey,
    this.onOpenRewind,
    required this.storageKey,
    required this.onOpenStorage,
    this.storageSummary,
    required this.healthKey,
    this.onOpenHealth,
    this.showChevron = false,
  });

  final Key? rewindKey;
  final VoidCallback? onOpenRewind;
  final Key storageKey;
  final VoidCallback onOpenStorage;
  final String? storageSummary;
  final Key healthKey;
  final VoidCallback? onOpenHealth;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CleanGroupCard(
      children: [
        if (rewindKey != null && onOpenRewind != null)
          LibraryNavRow(
            key: rewindKey,
            glyph: OrbitGlyph.history,
            label: l10n.libraryRewindThisFolder,
            showChevron: showChevron,
            onTap: onOpenRewind!,
          ),
        LibraryNavRow(
          key: storageKey,
          glyph: OrbitGlyph.storage,
          label: l10n.storageTitle,
          trailingText: storageSummary,
          showChevron: showChevron,
          onTap: onOpenStorage,
        ),
        if (onOpenHealth != null)
          LibraryNavRow(
            key: healthKey,
            glyph: OrbitGlyph.shieldCheck,
            label: l10n.settingsHealthTitle,
            showChevron: showChevron,
            onTap: onOpenHealth!,
          ),
      ],
    );
  }
}

/// Shared Recent folders card used by both the wide sidebar and mobile drawer.
class LibraryNavRecentFoldersCard extends StatelessWidget {
  const LibraryNavRecentFoldersCard({
    super.key,
    required this.recentFolders,
    required this.currentFolderId,
    required this.keyPrefix,
    required this.onOpenFolder,
    this.showChevron = false,
  });

  final List<FolderPathEntry> recentFolders;
  final String? currentFolderId;
  final String keyPrefix;
  final ValueChanged<String> onOpenFolder;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    return CleanGroupCard(
      children: [
        for (final folder in recentFolders)
          LibraryNavRow(
            key: ValueKey('$keyPrefix${folder.id}'),
            glyph: OrbitGlyph.folder,
            label: folder.name,
            selected: folder.id == currentFolderId,
            showChevron: showChevron,
            onTap: () => onOpenFolder(folder.id),
          ),
      ],
    );
  }
}

/// Pinned bottom footer holding the Settings entry inside a matching card.
class LibraryNavFooter extends StatelessWidget {
  const LibraryNavFooter({
    super.key,
    required this.settingsKey,
    required this.onOpenSettings,
  });

  final Key settingsKey;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: OrbitColors.settingsBackground,
        border: Border(
          top: BorderSide(color: OrbitColors.settingsDivider),
        ),
      ),
      child: CleanGroupCard(
        children: [
          LibraryNavRow(
            key: settingsKey,
            glyph: OrbitGlyph.settings,
            label: l10n.tabSettings,
            showChevron: true,
            onTap: onOpenSettings,
          ),
        ],
      ),
    );
  }
}

/// Wide-layout side panel with branded header, quick Import button, grouped
/// sections, recent folders, and pinned Settings footer.
class LibrarySidebar extends StatelessWidget {
  const LibrarySidebar({
    super.key,
    required this.recentFolders,
    required this.currentFolderId,
    required this.onOpenFolder,
    required this.onOpenFavorites,
    required this.onOpenCategories,
    required this.onOpenHidden,
    required this.onOpenStorage,
    required this.onImport,
    required this.onOpenSettings,
    this.mediaCard,
    required this.onOpenTags,
    this.onOpenFolders,
    this.onOpenTrash,
    this.onOpenHealth,
    this.onOpenRewind,
    this.browsingFolders = false,
    this.storageSummary,
  });

  final List<FolderPathEntry> recentFolders;
  final String? currentFolderId;
  final ValueChanged<String> onOpenFolder;
  final VoidCallback onOpenFavorites;
  final VoidCallback onOpenCategories;
  final VoidCallback onOpenHidden;
  final VoidCallback onOpenStorage;
  final VoidCallback onImport;
  final VoidCallback onOpenSettings;

  /// Media, Live TV and Music, when this vault has them.
  final Widget? mediaCard;
  final VoidCallback onOpenTags;
  final VoidCallback? onOpenFolders;
  final VoidCallback? onOpenTrash;
  final VoidCallback? onOpenHealth;
  final VoidCallback? onOpenRewind;
  final bool browsingFolders;
  final String? storageSummary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      key: const ValueKey('library-sidebar'),
      width: 276,
      decoration: BoxDecoration(
        color: OrbitColors.settingsBackground,
        border: Border(
          right: BorderSide(color: OrbitColors.settingsCardBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
              children: [
                LibraryNavHeader(
                  title: l10n.tabLibrary,
                  subtitle: storageSummary,
                ),
                LibraryNavActionTile(
                  key: const ValueKey('sidebar-import'),
                  glyph: OrbitGlyph.add,
                  label: l10n.libraryImport,
                  primary: true,
                  onTap: onImport,
                ),
                if (mediaCard != null) ...[
                  LibraryNavSectionLabel(l10n.navWatchListen),
                  mediaCard!,
                ],
                LibraryNavSectionLabel(l10n.homeCollectionsTitle),
                LibraryNavCollectionsCard(
                  categoriesKey: const ValueKey('sidebar-categories'),
                  onOpenCategories: onOpenCategories,
                  categoriesSelected:
                      currentFolderId == null && !browsingFolders,
                  foldersKey: const ValueKey('sidebar-folders'),
                  onOpenFolders: onOpenFolders,
                  foldersSelected: currentFolderId == null && browsingFolders,
                  favoritesKey: const ValueKey('sidebar-favorites'),
                  onOpenFavorites: onOpenFavorites,
                  hiddenKey: const ValueKey('sidebar-hidden'),
                  onOpenHidden: onOpenHidden,
                  tagsKey: const ValueKey('sidebar-tags'),
                  onOpenTags: onOpenTags,
                  trashKey: const ValueKey('sidebar-trash'),
                  onOpenTrash: onOpenTrash,
                ),
                LibraryNavSectionLabel(l10n.utilitiesTitle),
                LibraryNavUtilitiesCard(
                  rewindKey: currentFolderId != null
                      ? const ValueKey('sidebar-rewind')
                      : null,
                  onOpenRewind: currentFolderId != null ? onOpenRewind : null,
                  storageKey: const ValueKey('sidebar-storage'),
                  onOpenStorage: onOpenStorage,
                  storageSummary: storageSummary,
                  healthKey: const ValueKey('sidebar-health'),
                  onOpenHealth: onOpenHealth,
                ),
                if (recentFolders.isNotEmpty) ...[
                  LibraryNavSectionLabel(l10n.sidebarRecentFolders),
                  LibraryNavRecentFoldersCard(
                    recentFolders: recentFolders,
                    currentFolderId: currentFolderId,
                    keyPrefix: 'sidebar-recent-',
                    onOpenFolder: onOpenFolder,
                  ),
                ],
              ],
            ),
          ),
          LibraryNavFooter(
            settingsKey: const ValueKey('sidebar-settings'),
            onOpenSettings: onOpenSettings,
          ),
        ],
      ),
    );
  }
}
