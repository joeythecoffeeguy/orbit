import 'dart:async';

import 'package:flutter/foundation.dart';

import '../telegram_gateway/tdlib_gateway.dart';
import '../telegram_gateway/tdlib_transport.dart';
import 'media_models.dart';

/// What the host's player is doing, as written into the party message.
class PartyState {
  const PartyState({
    required this.chatId,
    required this.messageId,
    required this.position,
    required this.playing,
    required this.sentAt,
    this.ended = false,
    this.title = '',
  });

  /// The Telegram message that holds the video.
  final int chatId;
  final int messageId;
  final Duration position;
  final bool playing;

  /// The host's clock when [position] was read.
  final DateTime sentAt;
  final bool ended;
  final String title;

  static const _tag = 'orbit-party:1:';

  /// Where the host is at [now], going by the clocks of both phones.
  Duration target(DateTime now) {
    if (!playing) return position;
    final passed = now.difference(sentAt);
    return passed.isNegative ? position : position + passed;
  }

  /// The message text: a line for people, then one for Orbit.
  String encode() {
    final seconds = position.inSeconds;
    final clock = '${seconds ~/ 3600}:'
        '${(seconds ~/ 60 % 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
    final mark = ended ? '■' : (playing ? '▶' : '⏸');
    final state = ended ? 'x' : (playing ? '1' : '0');
    return 'Orbit watch party\n$title\n$mark $clock\n'
        '$_tag$chatId:$messageId:${position.inMilliseconds}:$state:'
        '${sentAt.millisecondsSinceEpoch}';
  }

  static PartyState? decode(String text) {
    final at = text.lastIndexOf(_tag);
    if (at < 0) return null;
    final parts = text.substring(at + _tag.length).trim().split(':');
    if (parts.length != 5) return null;
    final chat = int.tryParse(parts[0]);
    final message = int.tryParse(parts[1]);
    final position = int.tryParse(parts[2]);
    final sent = int.tryParse(parts[4]);
    if (chat == null || message == null || position == null || sent == null) {
      return null;
    }
    if (!const {'0', '1', 'x'}.contains(parts[3])) return null;
    final lines = text.substring(0, at).trim().split('\n');
    return PartyState(
      chatId: chat,
      messageId: message,
      position: Duration(milliseconds: position < 0 ? 0 : position),
      playing: parts[3] == '1',
      ended: parts[3] == 'x',
      sentAt: DateTime.fromMillisecondsSinceEpoch(sent),
      title: lines.length > 1 ? lines[1] : '',
    );
  }
}

typedef PartyMessage = ({int chatId, int id, String text});

/// Posts, edits and reads the party message in a group.
abstract class PartyLink {
  /// Posts [text] and gives the id of the message.
  Future<int> post(int chatId, String text);

  Future<void> edit(int chatId, int messageId, String text);

  /// The newest party message among the last messages of the group.
  Future<PartyMessage?> latest(int chatId);

  /// New and edited text messages, from every chat.
  Stream<PartyMessage> get changes;

  Future<void> watch(int chatId);

  Future<void> unwatch(int chatId);
}

class TdlibPartyLink implements PartyLink {
  TdlibPartyLink(this._router);

  final UpdateRouter _router;

  static Map<String, dynamic> _content(String text) => {
        '@type': 'inputMessageText',
        'text': {'@type': 'formattedText', 'text': text},
      };

  static String? _text(Object? content) {
    final map = tdlibAsMap(content);
    if (map == null || map['@type'] != 'messageText') return null;
    return tdlibAsString(tdlibAsMap(map['text'])?['text']);
  }

  @override
  Future<int> post(int chatId, String text) async {
    // TDLib first answers with a temporary id; the real one follows.
    final done = Completer<int>();
    int? temporary;
    final early = <Map<String, dynamic>>[];
    void settle(Map<String, dynamic> update) {
      if (done.isCompleted) return;
      if (tdlibAsInt(update['old_message_id']) != temporary) return;
      if (update['@type'] == 'updateMessageSendSucceeded') {
        done.complete(tdlibAsInt(tdlibAsMap(update['message'])?['id']));
      } else {
        done.completeError(StateError('send failed'));
      }
    }

    final subscription = _router.updates.listen((update) {
      final type = update['@type'];
      if (type != 'updateMessageSendSucceeded' &&
          type != 'updateMessageSendFailed') {
        return;
      }
      temporary == null ? early.add(update) : settle(update);
    });
    try {
      final message = await _router.sendRequest({
        '@type': 'sendMessage',
        'chat_id': chatId,
        'input_message_content': _content(text),
      });
      temporary = tdlibAsInt(message['id']);
      if (tdlibAsMap(message['sending_state']) == null) return temporary;
      early.forEach(settle);
      return await done.future.timeout(const Duration(seconds: 30));
    } finally {
      await subscription.cancel();
    }
  }

  @override
  Future<void> edit(int chatId, int messageId, String text) =>
      _router.sendRequest({
        '@type': 'editMessageText',
        'chat_id': chatId,
        'message_id': messageId,
        'input_message_content': _content(text),
      });

  @override
  Future<PartyMessage?> latest(int chatId) async {
    var from = 0;
    var read = 0;
    while (read < 100) {
      final response = await _router.sendRequest({
        '@type': 'getChatHistory',
        'chat_id': chatId,
        'from_message_id': from,
        'offset': 0,
        'limit': 50,
        'only_local': false,
      });
      final page = response['messages'] as List? ?? const [];
      if (page.isEmpty) break;
      for (final raw in page) {
        final message = tdlibAsMap(raw);
        if (message == null) continue;
        read++;
        from = tdlibAsInt(message['id']);
        final text = _text(message['content']);
        if (text != null && PartyState.decode(text) != null) {
          return (chatId: chatId, id: from, text: text);
        }
      }
    }
    return null;
  }

  @override
  Stream<PartyMessage> get changes => _router.updates.expand((update) {
        switch (update['@type']) {
          case 'updateMessageContent':
            final text = _text(update['new_content']);
            if (text == null) return const <PartyMessage>[];
            return [
              (
                chatId: tdlibAsInt(update['chat_id']),
                id: tdlibAsInt(update['message_id']),
                text: text,
              ),
            ];
          case 'updateNewMessage':
            final message = tdlibAsMap(update['message']);
            final text = _text(message?['content']);
            if (message == null || text == null) {
              return const <PartyMessage>[];
            }
            return [
              (
                chatId: tdlibAsInt(message['chat_id']),
                id: tdlibAsInt(message['id']),
                text: text,
              ),
            ];
        }
        return const <PartyMessage>[];
      });

  @override
  Future<void> watch(int chatId) async {
    try {
      await _router.sendRequest({'@type': 'openChat', 'chat_id': chatId});
    } on Object {
      // Updates still come, only later.
    }
  }

  @override
  Future<void> unwatch(int chatId) async {
    try {
      await _router.sendRequest({'@type': 'closeChat', 'chat_id': chatId});
    } on Object {
      // Nothing to close.
    }
  }
}

enum PartyRole { none, host, guest }

/// Watching together through a Telegram group. The host's player writes
/// where it is into one message and keeps editing it; the players of the
/// others in the group follow that message.
class WatchParty extends ChangeNotifier {
  WatchParty(this._link, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  /// A party whose host has been silent this long is over.
  static const stale = Duration(hours: 6);
  static const _beat = Duration(seconds: 20);
  static const _gap = Duration(seconds: 3);

  final PartyLink? _link;
  final DateTime Function() _now;

  PartyRole _role = PartyRole.none;
  int? _chatId;
  String _chatTitle = '';
  int? _messageId;
  PartyState? _state;
  StreamSubscription<PartyMessage>? _changes;
  DateTime? _lastSent;
  Timer? _later;
  PartyState? _waiting;
  Future<void> _sending = Future.value();

  bool get available => _link != null;
  PartyRole get role => _role;
  String get chatTitle => _chatTitle;

  /// What the host last said. Null for a host who has not played yet.
  PartyState? get state => _state;

  DateTime get now => _now();

  /// Gets ready to host in [chatId]: the next video played is shared.
  Future<void> host(int chatId, String chatTitle) async {
    await leave();
    _role = PartyRole.host;
    _chatId = chatId;
    _chatTitle = chatTitle;
    notifyListeners();
  }

  /// Tells the group where the host's player is. Sent at once when
  /// something changed, otherwise every twenty seconds.
  void report(MediaItem item, String title, Duration position, bool playing) {
    if (_role != PartyRole.host) return;
    final now = _now();
    final next = PartyState(
      chatId: item.chatId,
      messageId: item.messageId,
      position: position,
      playing: playing,
      sentAt: now,
      title: title,
    );
    final last = _state;
    final changed = last == null ||
        last.chatId != next.chatId ||
        last.messageId != next.messageId ||
        last.playing != playing ||
        (last.target(now) - position).abs() > const Duration(seconds: 2);
    final sent = _lastSent;
    if (!changed && sent != null && now.difference(sent) < _beat) return;
    if (sent != null && now.difference(sent) < _gap) {
      // Telegram limits edits: keep the newest and send it shortly.
      _waiting = next;
      _later ??= Timer(_gap - now.difference(sent), () {
        _later = null;
        final waiting = _waiting;
        _waiting = null;
        if (waiting != null && _role == PartyRole.host) _send(waiting);
      });
      return;
    }
    _send(next);
  }

  void _send(PartyState state) {
    final link = _link;
    final chat = _chatId;
    if (link == null || chat == null) return;
    _state = state;
    _lastSent = _now();
    _sending = _sending.then((_) async {
      try {
        final id = _messageId;
        if (id == null) {
          _messageId = await link.post(chat, state.encode());
        } else {
          await link.edit(chat, id, state.encode());
        }
        _failed = false;
      } on Object {
        _failed = true;
      }
      notifyListeners();
    });
  }

  bool _failed = false;

  /// True when the last message to the group did not go through.
  bool get failed => _failed;

  /// Joins the party running in [chatId]. Null when there is none.
  Future<PartyState?> join(int chatId, String chatTitle) async {
    final link = _link;
    if (link == null) return null;
    await leave();
    final found = await link.latest(chatId);
    final state = found == null ? null : PartyState.decode(found.text);
    if (found == null ||
        state == null ||
        state.ended ||
        _now().difference(state.sentAt) > stale) {
      return null;
    }
    _role = PartyRole.guest;
    _chatId = chatId;
    _chatTitle = chatTitle;
    _messageId = found.id;
    _state = state;
    await link.watch(chatId);
    _changes = link.changes.listen((message) {
      if (message.chatId != _chatId) return;
      final next = PartyState.decode(message.text);
      if (next == null) return;
      // A newer message is the host starting again.
      if (message.id != _messageId && message.id < (_messageId ?? 0)) return;
      _messageId = message.id;
      _state = next;
      notifyListeners();
    });
    notifyListeners();
    return state;
  }

  Future<void> leave() async {
    final link = _link;
    final chat = _chatId;
    final id = _messageId;
    final last = _state;
    final role = _role;
    _later?.cancel();
    _later = null;
    _waiting = null;
    await _changes?.cancel();
    _changes = null;
    _role = PartyRole.none;
    _chatId = null;
    _messageId = null;
    _state = null;
    _lastSent = null;
    _failed = false;
    notifyListeners();
    if (link == null || chat == null) return;
    if (role == PartyRole.guest) await link.unwatch(chat);
    if (role == PartyRole.host && id != null && last != null) {
      try {
        await _sending;
        await link.edit(
          chat,
          id,
          PartyState(
            chatId: last.chatId,
            messageId: last.messageId,
            position: last.position,
            playing: false,
            ended: true,
            sentAt: _now(),
            title: last.title,
          ).encode(),
        );
      } on Object {
        // The message stays as it was and goes stale.
      }
    }
  }

  @override
  void dispose() {
    _later?.cancel();
    unawaited(_changes?.cancel());
    super.dispose();
  }
}
