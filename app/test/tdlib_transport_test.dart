import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:orbit/tdlib_spike/tdlib_ffi.dart';
import 'package:orbit/telegram_gateway/gateway.dart';
import 'package:orbit/telegram_gateway/tdlib_auth.dart';
import 'package:orbit/telegram_gateway/tdlib_isolate_transport.dart';
import 'package:orbit/telegram_gateway/tdlib_transport.dart';

class _QueuedTransport implements TdlibTransport {
  final Queue<String> incoming = Queue<String>();
  final List<Map<String, dynamic>> sent = [];
  final List<double> timeouts = [];

  @override
  void send(String request) {
    final decoded = jsonDecode(request) as Map<String, dynamic>;
    sent.add(decoded);
    incoming.add(jsonEncode({'@type': 'ok', '@extra': decoded['@extra']}));
  }

  @override
  String? receive({double timeoutSeconds = 1.0}) {
    timeouts.add(timeoutSeconds);
    return incoming.isEmpty ? null : incoming.removeFirst();
  }

  @override
  String? execute(String request) => null;

  @override
  void close() {}
}

void main() {
  test('router drains queued updates and responses without blocking', () async {
    final transport = _QueuedTransport();
    for (var i = 0; i < 40; i++) {
      transport.incoming.add(jsonEncode({'@type': 'update$i'}));
    }
    final router = UpdateRouter.fromTransport(transport);
    final received = <String>[];
    final subscription = router.updates.listen(
      (message) => received.add(message['@type'] as String),
    );

    final response = await router
        .sendRequest({'@type': 'getOption', 'name': 'version'}).timeout(
            const Duration(seconds: 2));
    expect(response['@type'], 'ok');

    for (var i = 0; i < 100 && received.length < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(received, [for (var i = 0; i < 40; i++) 'update$i']);
    // Non-blocking receive: the poller must never wait inside receive.
    expect(transport.timeouts.toSet(), {0.0});

    await subscription.cancel();
    await router.close();
  });

  test('router times out unanswered requests, cleans up, and keeps working',
      () async {
    final sent = <Map<String, Object?>>[];
    final router = UpdateRouter(
      const Stream<Map<String, dynamic>>.empty(),
      sender: sent.add,
      requestTimeout: const Duration(milliseconds: 40),
    );
    addTearDown(router.close);

    final timedOut = router.sendRequest({'@type': 'slow'});
    final expiredExtra = sent.single['@extra'];
    await expectLater(
      timedOut,
      throwsA(
        isA<GatewayFailure>().having(
          (error) => error.message,
          'message',
          contains('timed out'),
        ),
      ),
    );

    // Late errors or responses for the expired request must not crash.
    router.handleDecoded({
      '@type': 'error',
      'code': 500,
      'message': 'late failure',
      '@extra': expiredExtra,
    });
    router.handleDecoded({'@type': 'ok', '@extra': expiredExtra});

    final next = router.sendRequest({'@type': 'fast'});
    router.handleDecoded({'@type': 'ok', '@extra': sent.last['@extra']});
    expect((await next)['@type'], 'ok');
  });

  test('router removes pending request when sender throws', () async {
    final router = UpdateRouter(
      const Stream<Map<String, dynamic>>.empty(),
      sender: (_) => throw StateError('send failed'),
      requestTimeout: const Duration(milliseconds: 20),
    );
    addTearDown(router.close);

    await expectLater(
      router.sendRequest({'@type': 'send'}),
      throwsA(isA<GatewayFailure>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 40));
  });

  test('decoded updates coalesce file progress and keep latest', () async {
    final transport = _QueuedTransport();
    for (final downloaded in [1, 2, 3]) {
      transport.incoming.add(jsonEncode(_fileUpdate(9, downloaded)));
    }
    transport.incoming.add(
      jsonEncode({
        '@type': 'updateNewMessage',
        'message': {'id': 1},
      }),
    );
    final events = <Map<String, dynamic>>[];
    final subscription = tdlibDecodedUpdates(
      transport,
      pollInterval: const Duration(milliseconds: 5),
    ).listen(events.add);
    addTearDown(subscription.cancel);

    for (var i = 0; i < 100 && events.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(events, hasLength(2));
    expect(events[0]['@type'], 'updateFile');
    final file = events[0]['file'] as Map<String, dynamic>;
    final local = file['local'] as Map<String, dynamic>;
    expect(local['downloaded_size'], 3);
    expect(events[1]['@type'], 'updateNewMessage');
  });

  test('decoded updates do not coalesce request responses with an extra',
      () async {
    final transport = _QueuedTransport();
    for (final extra in ['a', 'b']) {
      final file = _fileUpdate(9, 1)['file'] as Map<String, dynamic>;
      transport.incoming.add(
        jsonEncode({'@type': 'file', ...file, '@extra': extra}),
      );
    }
    final events = <Map<String, dynamic>>[];
    final subscription = tdlibDecodedUpdates(
      transport,
      pollInterval: const Duration(milliseconds: 5),
    ).listen(events.add);
    addTearDown(subscription.cancel);

    for (var i = 0; i < 100 && events.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(events.map((event) => event['@extra']), ['a', 'b']);
  });

  test('decoded updates bound queued events while listener is paused',
      () async {
    final transport = _QueuedTransport();
    const total = 60;
    for (var i = 0; i < total; i++) {
      transport.incoming.add(
        jsonEncode({
          '@type': 'updateNewMessage',
          'message': {'id': i},
        }),
      );
    }
    final received = <int>[];
    late StreamSubscription<Map<String, dynamic>> subscription;
    var pausedOnce = false;
    subscription = tdlibDecodedUpdates(
      transport,
      pollInterval: const Duration(milliseconds: 2),
      maxQueuedEvents: 4,
    ).listen((event) {
      received.add(((event['message'] as Map)['id']) as int);
      if (!pausedOnce) {
        pausedOnce = true;
        subscription.pause();
      }
    });
    addTearDown(subscription.cancel);

    await Future<void>.delayed(const Duration(milliseconds: 30));
    final remainingAfterPause = transport.incoming.length;
    expect(received.length, lessThan(total));
    expect(remainingAfterPause, greaterThanOrEqualTo(total - 8));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(transport.incoming.length, remainingAfterPause);

    subscription.resume();
    for (var i = 0; i < 500 && received.length < total; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(received, [for (var i = 0; i < total; i++) i]);
  });

  test('UpdateRouter.fromIsolate routes updates and sends request maps',
      () async {
    final incoming = StreamController<Map<String, dynamic>>();
    final sent = <Map<String, dynamic>>[];
    final session = TdlibIsolateSession.fromStream(
      incoming.stream,
      send: sent.add,
      onClose: incoming.close,
    );
    final router = UpdateRouter.fromIsolate(session);
    addTearDown(() async {
      await router.close();
      await session.close();
    });

    final future = router.sendRequest({'@type': 'getOption', 'name': 'x'});
    expect(sent, hasLength(1));
    final extra = sent.single['@extra'];
    incoming.add({'@type': 'ok', '@extra': extra});
    expect((await future)['@type'], 'ok');

    final updates = <Map<String, dynamic>>[];
    final sub = router.updates.listen(updates.add);
    addTearDown(sub.cancel);
    incoming.add({'@type': 'updateConnectionState'});
    await pumpEventQueue();
    expect(updates.single['@type'], 'updateConnectionState');
  });

  test('awaitFileProgress wakes early, times out cleanly, and fails on close',
      () async {
    final router = UpdateRouter(
      const Stream<Map<String, dynamic>>.empty(),
      sender: (_) {},
    );

    final timedOut = await router.awaitFileProgress(
      7,
      (p) => p.downloadedPrefixSize >= 10,
      timeout: const Duration(milliseconds: 20),
    );
    expect(timedOut, isNull);

    final waiting = router.awaitFileProgress(
      7,
      (p) => p.downloadedPrefixSize >= 10,
      timeout: const Duration(seconds: 2),
    );
    final sw = Stopwatch()..start();
    Timer(const Duration(milliseconds: 10), () {
      router.handleDecoded(_fileUpdate(7, 10));
    });
    final hit = await waiting;
    sw.stop();
    expect(hit, isNotNull);
    expect(hit!.downloadedPrefixSize, 10);
    expect(sw.elapsed, lessThan(const Duration(milliseconds: 500)));

    final closedWait = router.awaitFileProgress(
      8,
      (p) => p.downloadedPrefixSize >= 10,
      timeout: const Duration(seconds: 2),
    );
    final expectation = expectLater(closedWait, throwsA(isA<GatewayFailure>()));
    await router.close();
    await expectation;
  });

  test('prepareTdlibMessageForTransfer pre-decodes filePart base64', () {
    final raw = Uint8List.fromList([10, 20, 30, 40, 50]);
    final padded = base64Encode(raw);
    final unpadded = padded.replaceAll('=', '');

    for (final encoded in [padded, unpadded]) {
      final prepared = prepareTdlibMessageForTransfer({
        '@type': 'filePart',
        'data': encoded,
        '@extra': 'e1',
      });
      expect(prepared['data'], isA<TransferableTypedData>());
      final bytes = (prepared['data'] as TransferableTypedData)
          .materialize()
          .asUint8List();
      expect(bytes, raw);
      expect(prepared['@extra'], 'e1');
    }

    final invalid = prepareTdlibMessageForTransfer({
      '@type': 'filePart',
      'data': '***not-base64***',
    });
    expect(invalid['data'], '***not-base64***');
  });

  test('coalesceTdlibUpdate coalesces progress and flushes completed state',
      () {
    final pending = <Object, Map<String, dynamic>>{};
    expect(coalesceTdlibUpdate(pending, _fileUpdate(4, 1), 1), isFalse);
    expect(coalesceTdlibUpdate(pending, _fileUpdate(4, 2), 2), isFalse);
    expect(pending, hasLength(1));
    expect(
      ((pending.values.single['file'] as Map)['local']
          as Map)['downloaded_size'],
      2,
    );

    // Completed update triggers immediate flush so a later update cannot drop it.
    final completed = {
      '@type': 'updateFile',
      'file': {
        '@type': 'file',
        'id': 4,
        'local': {
          '@type': 'localFile',
          'downloaded_size': 3,
          'downloaded_prefix_size': 3,
          'is_downloading_completed': true,
        },
      },
    };
    expect(coalesceTdlibUpdate(pending, completed, 3), isTrue);
    expect(isCompletedFileUpdate(completed), isTrue);
    expect(pending, hasLength(1));

    // Responses with @extra are never coalesced.
    expect(
      coalesceTdlibUpdate(
        pending,
        {..._fileUpdate(4, 9), '@extra': 'r1'},
        4,
      ),
      isFalse,
    );
    expect(pending, hasLength(2));
  });

  test('nulTerminatedLength handles chunk boundaries and missing terminator',
      () {
    expect(
      nulTerminatedLength((i) => i == 0 ? 0 : 1, maxBytes: 16, available: 16),
      0,
    );
    expect(
      nulTerminatedLength(
        (i) => i == 5000 ? 0 : 65,
        maxBytes: 8192,
        available: 8192,
      ),
      5000,
    );
    expect(
      () => nulTerminatedLength((_) => 65, maxBytes: 8192, available: 100),
      throwsA(isA<StateError>()),
    );
  });

  test('closeTdlibController does not hang without a listener', () async {
    final unlistened = StreamController<Map<String, dynamic>>();
    await closeTdlibController(unlistened)
        .timeout(const Duration(milliseconds: 200));
    expect(unlistened.isClosed, isTrue);

    final listened = StreamController<Map<String, dynamic>>();
    final done = Completer<void>();
    listened.stream.listen((_) {}, onDone: done.complete);
    await closeTdlibController(listened)
        .timeout(const Duration(milliseconds: 200));
    await done.future.timeout(const Duration(milliseconds: 200));
    expect(listened.isClosed, isTrue);
  });

  test('awaitTdlibIsolateExit reuses single exit future across timeout kill',
      () async {
    final exitPort = ReceivePort();
    addTearDown(exitPort.close);
    var killCalls = 0;

    final exited = await awaitTdlibIsolateExit(
      exitPort,
      gracefulTimeout: const Duration(milliseconds: 20),
      killTimeout: const Duration(milliseconds: 200),
      onTimeoutKill: () {
        killCalls++;
        exitPort.sendPort.send(null);
      },
    );

    expect(killCalls, 1);
    expect(exited, isTrue);
  });

  test('awaitTdlibIsolateExit returns false when forced kill also times out',
      () async {
    final exitPort = ReceivePort();
    addTearDown(exitPort.close);
    var killCalls = 0;

    final exited = await awaitTdlibIsolateExit(
      exitPort,
      gracefulTimeout: const Duration(milliseconds: 20),
      killTimeout: const Duration(milliseconds: 20),
      onTimeoutKill: () => killCalls++,
    );

    expect(killCalls, 1);
    expect(exited, isFalse);
  });

  test('TdlibIsolateSession.spawn throws cleanly for missing library',
      () async {
    await expectLater(
      TdlibIsolateSession.spawn(libraryPath: '/nonexistent/libtdjson.so'),
      throwsA(isA<ArgumentError>()),
    );
  });
}

Map<String, dynamic> _fileUpdate(int id, int downloaded) {
  return {
    '@type': 'updateFile',
    'file': {
      '@type': 'file',
      'id': id,
      'local': {
        '@type': 'localFile',
        'downloaded_size': downloaded,
        'downloaded_prefix_size': downloaded,
      },
    },
  };
}
