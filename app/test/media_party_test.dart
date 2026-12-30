import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/db/database.dart';
import 'package:orbit/l10n/l10n.dart';
import 'package:orbit/main.dart';
import 'package:orbit/media/channel_source.dart';
import 'package:orbit/media/media_home_layout.dart';
import 'package:orbit/media/media_providers.dart';
import 'package:orbit/media/media_settings_screen.dart';
import 'package:orbit/media/media_library.dart';
import 'package:orbit/media/media_models.dart';
import 'package:orbit/media/media_widgets.dart';
import 'package:orbit/media/watch_party.dart';
import 'package:orbit/vault/vault_service.dart';

class _Group implements PartyLink {
  final messages = <int, String>{};
  final _changes = StreamController<PartyMessage>.broadcast();
  var edits = 0;
  var fail = false;
  final watched = <int>[];

  @override
  Stream<PartyMessage> get changes => _changes.stream;

  @override
  Future<int> post(int chatId, String text) async {
    if (fail) throw StateError('no rights');
    final id = messages.length + 1;
    messages[id] = text;
    _changes.add((chatId: chatId, id: id, text: text));
    return id;
  }

  @override
  Future<void> edit(int chatId, int messageId, String text) async {
    edits++;
    messages[messageId] = text;
    _changes.add((chatId: chatId, id: messageId, text: text));
  }

  @override
  Future<PartyMessage?> latest(int chatId) async {
    for (final id in messages.keys.toList().reversed) {
      if (PartyState.decode(messages[id]!) != null) {
        return (chatId: chatId, id: id, text: messages[id]!);
      }
    }
    return null;
  }

  @override
  Future<void> watch(int chatId) async => watched.add(chatId);

  @override
  Future<void> unwatch(int chatId) async => watched.remove(chatId);
}

const _film = MediaItem(
  chatId: -100,
  messageId: 7,
  fileName: 'Salt.Road.mkv',
  size: 1,
);

void main() {
  test('the party message is read back as it was written', () {
    final sent = DateTime(2026, 12, 29, 20);
    final state = PartyState(
      chatId: -1001234,
      messageId: 77,
      position: const Duration(minutes: 61, seconds: 5),
      playing: true,
      sentAt: sent,
      title: 'Salt: Road.mkv',
    );
    final text = state.encode();
    expect(text, contains('▶ 1:01:05'));
    final read = PartyState.decode(text)!;
    expect(read.chatId, -1001234);
    expect(read.messageId, 77);
    expect(read.position, state.position);
    expect(read.playing, isTrue);
    expect(read.ended, isFalse);
    expect(read.title, 'Salt: Road.mkv');
    expect(
      read.target(sent.add(const Duration(seconds: 9))),
      const Duration(minutes: 61, seconds: 14),
    );
    // A slow clock on the guest's phone does not send them backwards.
    expect(
      read.target(sent.subtract(const Duration(seconds: 3))),
      state.position,
    );
    expect(PartyState.decode('hello'), isNull);
    expect(PartyState.decode('orbit-party:1:a:b:c:1:9'), isNull);
    expect(PartyState.decode('orbit-party:1:1:2:3:9:9'), isNull);
  });

  test('a host posts once, edits on changes, and a guest follows', () async {
    final group = _Group();
    var clock = DateTime(2026, 12, 29, 20);
    final host = WatchParty(group, now: () => clock);
    final guest = WatchParty(group, now: () => clock);

    expect(await guest.join(5, 'Friends'), isNull);
    expect(guest.role, PartyRole.none);

    await host.host(5, 'Friends');
    host.report(_film, 'Salt Road', const Duration(seconds: 10), true);
    await pumpEventQueue();
    expect(group.messages.length, 1);

    final joined = (await guest.join(5, 'Friends'))!;
    expect(joined.messageId, 7);
    expect(guest.role, PartyRole.guest);
    expect(group.watched, [5]);

    // Steady playback says nothing new until the twenty second beat.
    clock = clock.add(const Duration(seconds: 5));
    host.report(_film, 'Salt Road', const Duration(seconds: 15), true);
    await pumpEventQueue();
    expect(group.edits, 0);
    clock = clock.add(const Duration(seconds: 16));
    host.report(_film, 'Salt Road', const Duration(seconds: 31), true);
    await pumpEventQueue();
    expect(group.edits, 1);

    // A pause goes out at once and reaches the guest.
    clock = clock.add(const Duration(seconds: 4));
    host.report(_film, 'Salt Road', const Duration(seconds: 35), false);
    await pumpEventQueue();
    expect(group.edits, 2);
    expect(guest.state!.playing, isFalse);
    expect(guest.state!.target(clock), const Duration(seconds: 35));

    // A jump is a change as well.
    clock = clock.add(const Duration(seconds: 4));
    host.report(_film, 'Salt Road', const Duration(minutes: 30), false);
    await pumpEventQueue();
    expect(guest.state!.position, const Duration(minutes: 30));

    await host.leave();
    expect(guest.state!.ended, isTrue);
    expect(group.messages.length, 1);
    await guest.leave();
    expect(group.watched, isEmpty);

    // An ended party cannot be joined, nor one gone stale.
    expect(await guest.join(5, 'Friends'), isNull);
  });

  test('quick changes are held back, and a stale party is not joined',
      () async {
    final group = _Group();
    var clock = DateTime(2026, 12, 29, 20);
    final host = WatchParty(group, now: () => clock);
    await host.host(5, 'Friends');
    host.report(_film, 'x', Duration.zero, true);
    await pumpEventQueue();
    clock = clock.add(const Duration(seconds: 1));
    host.report(_film, 'x', const Duration(seconds: 1), false);
    await pumpEventQueue();
    expect(group.edits, 0);
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    await pumpEventQueue();
    expect(group.edits, 1);
    expect(PartyState.decode(group.messages[1]!)!.playing, isFalse);

    clock = clock.add(const Duration(hours: 7));
    final guest = WatchParty(group, now: () => clock);
    expect(await guest.join(5, 'Friends'), isNull);
  });

  test('a group that cannot be posted to is reported', () async {
    final group = _Group()..fail = true;
    final host = WatchParty(group);
    await host.host(5, 'Friends');
    host.report(_film, 'x', Duration.zero, true);
    await pumpEventQueue();
    expect(host.failed, isTrue);
  });

  test('home rows and poster size are kept', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final layout = MediaHomeLayout(db);
    await layout.load();
    expect(layout.shows(HomeRow.popularMovies), isTrue);
    expect(layout.posterWidth, 118);
    await layout.setShown(HomeRow.popularMovies, false);
    await layout.setSize(5);
    final again = MediaHomeLayout(db);
    await again.load();
    expect(again.shows(HomeRow.popularMovies), isFalse);
    expect(again.shows(HomeRow.recentlyAdded), isTrue);
    expect(again.size, 2);
    expect(again.posterWidth, 144);
  });

  test('a new episode is told about once, and only when asked for', () async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    final l10n = lookupAppLocalizations(const Locale('en'));
    final posted = <String>[];
    var allowed = true;
    final notices = EpisodeNotices(
      db,
      post: (id, title, text) async {
        if (allowed) posted.add('$title | $text');
        return allowed;
      },
    );
    final now = DateTime(2026, 12, 29, 21);
    const show = TitleInfo(
      kind: MediaKind.tv,
      tmdbId: 9,
      name: 'Tidewater',
    );
    CalendarEntry entry(DateTime date, int episode) => (
          title: show,
          date: date,
          season: 2,
          episode: episode,
          name: 'Low Water',
        );
    Future<List<CalendarEntry>?> calendar(DateTime _) async => [
          entry(DateTime(2026, 12, 20), 1),
          entry(DateTime(2026, 12, 28), 2),
          entry(DateTime(2026, 12, 29), 3),
          entry(DateTime(2027, 1, 5), 4),
        ];

    expect(await notices.check(calendar, l10n, now: now), 0);
    await notices.setOn(true);
    allowed = false;
    expect(await notices.check(calendar, l10n, now: now), 0);
    allowed = true;
    expect(await notices.check(calendar, l10n, now: now), 2);
    expect(posted.first, 'Tidewater | New episode: S2 E2 · Low Water');
    expect(await notices.check(calendar, l10n, now: now), 0);

    final again = EpisodeNotices(db, post: (_, __, ___) async => true);
    expect(await again.check(calendar, l10n, now: now), 0);
    expect(again.on, isTrue);
  });

  testWidgets('the layout screen hides a row and steps the poster size',
      (tester) async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, r, _) {
              ref = r;
              return const MediaTheme(child: MediaHomeLayoutScreen());
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('layout-trendingSeries')));
    await tester.pumpAndSettle();
    expect(
      ref.read(mediaHomeLayoutProvider).shows(HomeRow.trendingSeries),
      isFalse,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('layout-size-more')),
      200,
    );
    expect(find.text('Medium'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('layout-size-more')));
    await tester.tap(find.byKey(const ValueKey('layout-size-more')));
    await tester.pumpAndSettle();
    expect(find.text('Large'), findsOneWidget);
  });

  testWidgets('Media settings lists its sections and opens one',
      (tester) async {
    final db = OrbitDatabase.memory();
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          watchPartyProvider.overrideWith((ref) => WatchParty(_Group())),
          mediaLibraryProvider.overrideWith(
            (ref) => MediaLibrary(db: db, source: _NoSource()),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaTheme(child: MediaSettingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in [
      'channels',
      'servers',
      'debrid',
      'usenet',
      'torrents',
      'simkl',
    ]) {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('settings-$key')),
        200,
      );
      if (key == 'usenet') expect(find.text('Not set up'), findsNWidgets(3));
    }
    final playback = find.byKey(const ValueKey('settings-playback'));
    await tester.scrollUntilVisible(playback, 200);
    expect(find.byKey(const ValueKey('settings-party')), findsOneWidget);
    await tester.tap(playback);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('player-auto-next')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final changes = find.byKey(const ValueKey('settings-changes'));
    await tester.scrollUntilVisible(changes, 200);
    expect(find.byKey(const ValueKey('settings-update')), findsOneWidget);
    await tester.tap(changes);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('VERSION 0.58.0'), 200);
    expect(find.text('VERSION 0.58.0'), findsOneWidget);
    expect(
      find.text('Usenet playback with your own provider and indexer'),
      findsOneWidget,
    );
  });
}

class _NoSource implements MediaChannelSource {
  @override
  Future<List<MediaChat>> listChats() async => const [];

  @override
  Future<List<PublicChat>> searchPublic(String query) async => const [];

  @override
  Future<List<MediaItem>> fetchMedia(int chatId, {String? username}) async =>
      const [];

  @override
  Future<MediaStreamHandle> openStream(MediaItem item) =>
      throw UnimplementedError();
}
