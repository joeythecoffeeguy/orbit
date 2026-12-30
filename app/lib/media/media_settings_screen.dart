import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../updates/update_controller.dart';
import '../updates/update_sheet.dart';
import 'live_tv_screen.dart';
import 'media_channels_screen.dart';
import 'media_collections.dart';
import 'media_home_layout.dart';
import 'media_mdblist_screen.dart';
import 'media_party_screen.dart';
import 'media_player_options_screen.dart';
import 'media_providers.dart';
import 'media_review_screen.dart';
import 'media_server_screens.dart';
import 'media_simkl_screen.dart';
import 'media_trakt_screen.dart';
import 'media_usenet_screen.dart';
import 'media_storage_screen.dart';
import 'media_widgets.dart';
import 'watch_party.dart';

/// Everything about Media that is set up rather than watched, in one place.
class MediaSettingsScreen extends ConsumerWidget {
  const MediaSettingsScreen({super.key});

  Future<void> _editToken(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final controller = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.mediaTokenTitle),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: InputDecoration(labelText: l10n.mediaTokenLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l10n.mediaCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, controller.text),
            child: Text(l10n.mediaSave),
          ),
        ],
      ),
    );
    if (token == null || token.trim().isEmpty) return;
    await ref.read(mediaLibraryProvider).setToken(token);
  }

  Future<void> _openUpdates(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(updateControllerProvider.notifier);
    final current = ref.read(updateControllerProvider);
    if (current.release != null && current.phase != UpdatePhase.checking) {
      await showUpdateSheet(context);
      return;
    }
    await controller.checkForUpdate();
    if (!context.mounted) return;
    final next = ref.read(updateControllerProvider);
    if (next.release != null && next.phase == UpdatePhase.available) {
      await showUpdateSheet(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final update = ref.watch(updateControllerProvider);
    final library = ref.watch(mediaLibraryProvider);
    final servers = ref.watch(mediaServersProvider).servers.length;
    final debrid = ref.watch(debridProvider).kind;
    final usenet = ref.watch(usenetProvider);
    final storage = ref.watch(mediaStorageProvider);
    final torrents = ref.watch(torrentPlayProvider);
    final party = ref.watch(watchPartyProvider);
    final notices = ref.watch(episodeNoticesProvider);
    void open(Widget screen) =>
        unawaited(Navigator.of(context).push(mediaRoute<void>(screen)));
    return MediaSheetScaffold(
      title: l10n.settingsTitle,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          MediaGroupLabel(l10n.settingsLibrary),
          MediaGroup(
            children: [
              MediaRow(
                key: const ValueKey('settings-channels'),
                icon: Icons.forum_rounded,
                title: l10n.mediaChannels,
                value: '${library.channels.length}',
                onTap: () => open(const MediaChannelsScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-review'),
                icon: Icons.rule_folder_rounded,
                title: l10n.mediaForReview,
                value: '${library.unmatched.length}',
                onTap: () => open(const MediaReviewScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-collections'),
                icon: Icons.view_carousel_rounded,
                title: l10n.collectionsTitle,
                onTap: () => open(const MediaCollectionsScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-profiles'),
                icon: Icons.account_circle_rounded,
                title: l10n.profilesTitle,
                onTap: () => open(const MediaProfilesScreen()),
              ),
            ],
          ),
          MediaGroupLabel(l10n.settingsSources),
          MediaGroup(
            children: [
              MediaRow(
                key: const ValueKey('settings-addons'),
                icon: Icons.extension_rounded,
                title: l10n.addonManage,
                onTap: () => open(const LiveSourcesScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-servers'),
                icon: Icons.dns_rounded,
                title: l10n.serversTitle,
                value: servers == 0 ? null : '$servers',
                onTap: () => open(const MediaServersScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-debrid'),
                icon: Icons.cloud_download_rounded,
                title: l10n.debridTitle,
                value: debrid?.label ?? l10n.debridNotSet,
                onTap: () => open(const MediaDebridScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-storage'),
                icon: Icons.cloud_rounded,
                title: l10n.storageTitle,
                value: storage.accounts.isEmpty
                    ? l10n.debridNotSet
                    : '${storage.accounts.length}',
                onTap: () => open(const MediaStorageScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-usenet'),
                icon: Icons.newspaper_rounded,
                title: l10n.usenetTitle,
                value: usenet.ready
                    ? Uri.parse(usenet.indexer).host
                    : l10n.debridNotSet,
                onTap: () => open(const MediaUsenetScreen()),
              ),
              MediaSwitchRow(
                key: const ValueKey('settings-torrents'),
                icon: Icons.hub_rounded,
                title: l10n.torrentDirect,
                subtitle: l10n.torrentDirectNote,
                value: torrents.on,
                onChanged: (on) => unawaited(torrents.setOn(on)),
              ),
            ],
          ),
          MediaGroupLabel(l10n.settingsAccounts),
          MediaGroup(
            children: [
              MediaRow(
                key: const ValueKey('media-token'),
                icon: Icons.key_rounded,
                title: l10n.mediaTokenTitle,
                onTap: () => unawaited(_editToken(context, ref)),
              ),
              MediaRow(
                key: const ValueKey('settings-simkl'),
                icon: Icons.sync_rounded,
                title: 'Simkl',
                onTap: () => open(const MediaSimklScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-trakt'),
                icon: Icons.sync_rounded,
                title: 'Trakt',
                onTap: () => open(const MediaTraktScreen()),
              ),
              MediaRow(
                key: const ValueKey('settings-mdblist'),
                icon: Icons.star_rounded,
                title: 'MDBList',
                onTap: () => open(const MediaMdbListScreen()),
              ),
            ],
          ),
          MediaGroupLabel(l10n.settingsWatching),
          MediaGroup(
            children: [
              MediaRow(
                key: const ValueKey('settings-playback'),
                icon: Icons.play_circle_rounded,
                title: l10n.playerOptionsTitle,
                onTap: () => open(const MediaPlayerOptionsScreen()),
              ),
              if (party.available)
                MediaRow(
                  key: const ValueKey('settings-party'),
                  icon: Icons.groups_rounded,
                  title: l10n.partyTitle,
                  value: party.role == PartyRole.none ? null : party.chatTitle,
                  onTap: () => open(const MediaPartyScreen()),
                ),
              MediaSwitchRow(
                key: const ValueKey('settings-notices'),
                icon: Icons.notifications_rounded,
                title: l10n.noticeToggle,
                value: notices.on,
                onChanged: (on) => unawaited(notices.setOn(on)),
              ),
              MediaRow(
                key: const ValueKey('settings-layout'),
                icon: Icons.dashboard_customize_rounded,
                title: l10n.settingsHomeLayout,
                onTap: () => open(const MediaHomeLayoutScreen()),
              ),
            ],
          ),
          MediaGroupLabel(l10n.settingsApp),
          MediaGroup(
            children: [
              MediaRow(
                key: const ValueKey('settings-update'),
                icon: Icons.system_update_rounded,
                title: l10n.updateStatusCheck,
                subtitle: update.currentVersion == null
                    ? null
                    : l10n.updateVersionOnly(update.currentVersion!),
                value: switch (update.phase) {
                  UpdatePhase.checking => l10n.updateStatusChecking,
                  UpdatePhase.upToDate => l10n.settingsUpToDate,
                  UpdatePhase.error => l10n.settingsUpdateFailed,
                  _ => update.release == null
                      ? null
                      : l10n.updateVersionOnly(update.release!.version),
                },
                onTap: () => unawaited(_openUpdates(context, ref)),
              ),
              MediaRow(
                key: const ValueKey('settings-changes'),
                icon: Icons.new_releases_rounded,
                title: l10n.updateWhatsNew,
                onTap: () => open(const MediaChangesScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What changed in each version of Orbit Media, newest first.
class MediaChangesScreen extends StatelessWidget {
  const MediaChangesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final changes = [
      ('0.67.0', l10n.changes067),
      ('0.66.0', l10n.changes066),
      ('0.65.0', l10n.changes065),
      ('0.64.0', l10n.changes064),
      ('0.63.0', l10n.changes063),
      ('0.61.0', l10n.changes061),
      ('0.60.0', l10n.changes060),
      ('0.59.0', l10n.changes059),
      ('0.58.0', l10n.changes058),
      ('0.57.0', l10n.changes057),
      ('0.56.0', l10n.changes056),
      ('0.55.0', l10n.changes055),
      ('0.54.0', l10n.changes054),
      ('0.53.0', l10n.changes053),
      ('0.52.0', l10n.changes052),
      ('0.51.0', l10n.changes051),
      ('0.50.0', l10n.changes050),
    ];
    return MediaSheetScaffold(
      title: l10n.updateWhatsNew,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          for (final (index, (version, text)) in changes.indexed) ...[
            MediaGroupLabel(l10n.updateVersionOnly(version)),
            MediaGroup(
              children: [
                for (final line in text.split('\n'))
                  MediaRow(
                    key: index == 0 ? ValueKey('change-$line') : null,
                    icon: Icons.check_rounded,
                    title: line,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
