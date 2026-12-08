import 'dart:async';
import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

final class _Rig {
  _Rig() {
    client = testClient(store: store, server: server, clock: clock);
  }

  final MemoryStore store = MemoryStore();
  final FakeServer server = FakeServer();
  final FakeClock clock = FakeClock();
  late final AudimusClient client;

  Future<String> save(String note, {int screenshots = 0}) async {
    final state = (await client.openSheet())
        .withNote(note)
        .withScreenshot(screenshots > 0);
    final result = await client.submit(
      state,
      screenshots: [for (var i = 1; i <= screenshots; i++) testScreenshot(i)],
    );
    return result.key;
  }

  Future<void> seedAttachment(
    String key,
    String parentKey, {
    bool withBody = true,
  }) async {
    final entry = OutboxEntry(
      key: key,
      kind: OutboxKind.screenshot,
      path: Protocol.pathsAttachments,
      createdAtMs: clock.now.millisecondsSinceEpoch,
      bodyBytes: 2,
      parentKey: parentKey,
    );
    await store.write(Outbox.entryStoreKey(key), jsonEncode(entry.toJson()));
    if (withBody) {
      await store.write(Outbox.bodyStoreKey(key), '{}');
    }
  }

  Future<void> seedReceipt(Receipt receipt) => store.write(
    ReceiptBook.storeKey(receipt.key),
    jsonEncode(receipt.toJson()),
  );

  Map<String, Object?> entry(String key) =>
      jsonDecode(store.snapshot[Outbox.entryStoreKey(key)]!)
          as Map<String, Object?>;
}

void main() {
  test('a pass that runs out of time stops before the next send', () async {
    final rig = _Rig();
    await rig.save('one');
    rig.clock.advance(const Duration(seconds: 1));
    await rig.save('two');
    rig.clock.advance(const Duration(seconds: 1));
    await rig.save('three');
    rig.server.onRequest =
        (_) => rig.clock.advance(const Duration(seconds: 300));

    final result = await rig.client.drain(DrainTrigger.tap);

    expect(result.stop, DrainStop.budget);
    expect(result.accepted, 2);
    expect(result.remaining, 1);
    expect(rig.server.requests.length, 2);
  });

  test(
    'a second pass while one is running is told so and sends nothing',
    () async {
      final rig = _Rig();
      await rig.save('one');
      final release = Completer<void>();
      final inside = Completer<void>();
      final client = AudimusClient(
        config: testConfig(),
        store: rig.store,
        clock: rig.clock.call,
        send: (request) async {
          inside.complete();
          await release.future;
          return rig.server.handle(request);
        },
      );

      final first = client.drain(DrainTrigger.tap);
      await inside.future;
      final second = await client.drain(DrainTrigger.tap);
      expect(second.stop, DrainStop.alreadyRunning);
      expect(second.accepted, 0);
      expect(second.remaining, 1);

      release.complete();
      final done = await first;
      expect(done.accepted, 1);
      expect(rig.server.requests.length, 1);
    },
  );

  test('the lock is released when a pass fails', () async {
    final rig = _Rig();
    await rig.save('one');
    final broken = _ThrowingStore(rig.store);
    final client = AudimusClient(
      config: testConfig(),
      store: broken,
      clock: rig.clock.call,
      send: rig.server.handle,
    );
    broken.failReads = true;
    await expectLater(client.drain(DrainTrigger.tap), throwsStateError);
    broken.failReads = false;
    final result = await client.drain(DrainTrigger.tap);
    expect(result.stop, DrainStop.finished);
    expect(result.accepted, 1);
  });

  test('a note and its attachments go out in one pass once accepted', () async {
    final rig = _Rig();
    final key = await rig.save('with picture', screenshots: 2);
    final result = await rig.client.drain(DrainTrigger.launch);
    expect(result.accepted, 3);
    expect(rig.server.requests.map((request) => request.key), [
      key,
      '$key.s1',
      '$key.s2',
    ]);
  });

  test(
    'attachments of a refused report are dropped without a request',
    () async {
      final rig = _Rig();
      await rig.seedAttachment('ak_gone.s1', 'ak_gone');
      await rig.seedReceipt(
        const Receipt(
          key: 'ak_gone',
          state: ReceiptState.refused,
          createdAtMs: 1,
        ),
      );
      final result = await rig.client.drain(DrainTrigger.tap);
      expect(result.remaining, 0);
      expect(rig.server.requests, isEmpty);
    },
  );

  test('an attachment whose note is simply gone is still sent', () async {
    final rig = _Rig();
    await rig.seedAttachment('ak_gone.s1', 'ak_gone');
    final result = await rig.client.drain(DrainTrigger.tap);
    expect(result.accepted, 1);
    expect(rig.server.requests.single.key, 'ak_gone.s1');
  });

  test('a refused attachment leaves its accepted note alone', () async {
    final rig = _Rig();
    final key = await rig.save('with picture', screenshots: 1);
    var calls = 0;
    final client = AudimusClient(
      config: testConfig(),
      store: rig.store,
      clock: rig.clock.call,
      send: (request) async {
        calls++;
        if (request.url.path.endsWith('attachments')) {
          return const TransportResponse(
            status: 400,
            body: '{"refused":"bad image"}',
          );
        }
        return rig.server.handle(request);
      },
    );
    final result = await client.drain(DrainTrigger.tap);
    expect(result.accepted, 1);
    expect(result.refused, 1);
    expect(result.remaining, 0);
    expect(calls, 2);
    final receipts = await client.receipts();
    expect(receipts.single.key, key);
    expect(receipts.single.state, ReceiptState.checking);
  });

  test(
    'a note is removed only after the server has answered with an id',
    () async {
      final rig = _Rig();
      final key = await rig.save('careful');
      var savedDuringSend = false;
      rig.server.onRequest = (_) {
        savedDuringSend = rig.store.snapshot.containsKey(
          Outbox.entryStoreKey(key),
        );
      };
      rig.server.setScript([
        {
          'respond': {
            'status': 200,
            'headers': <String, Object?>{},
            'body': '{"ok":true}',
          },
        },
      ]);
      await rig.client.drain(DrainTrigger.tap);
      expect(savedDuringSend, isTrue);
      expect(rig.store.snapshot.containsKey(Outbox.entryStoreKey(key)), isTrue);
      rig.server.setScript([]);
      await rig.client.drain(DrainTrigger.tap);
      expect(
        rig.store.snapshot.containsKey(Outbox.entryStoreKey(key)),
        isFalse,
      );
      expect(rig.store.snapshot.containsKey(Outbox.bodyStoreKey(key)), isFalse);
    },
  );

  test('backoff doubles with every failure', () async {
    final rig = _Rig();
    final key = await rig.save('slow server');
    rig.server.setScript([
      {
        'respond': {'status': 500, 'headers': <String, Object?>{}, 'body': ''},
        'times': 3,
      },
    ]);
    final start = rig.clock.now.millisecondsSinceEpoch;
    await rig.client.drain(DrainTrigger.tap);
    expect(rig.entry(key)['nextAttemptAtMs'], start + 30000);
    await rig.client.drain(DrainTrigger.tap);
    expect(rig.entry(key)['nextAttemptAtMs'], start + 60000);
    await rig.client.drain(DrainTrigger.tap);
    expect(rig.entry(key)['nextAttemptAtMs'], start + 120000);
  });

  test('Retry-After beats the backoff when it is longer', () async {
    final rig = _Rig();
    final key = await rig.save('throttled');
    rig.server.setScript([
      {
        'respond': {
          'status': 429,
          'headers': {'Retry-After': '600'},
          'body': '',
        },
      },
    ]);
    final start = rig.clock.now.millisecondsSinceEpoch;
    await rig.client.drain(DrainTrigger.tap);
    expect(rig.entry(key)['nextAttemptAtMs'], start + 600000);

    rig.clock.advance(const Duration(seconds: 599));
    expect((await rig.client.drain(DrainTrigger.background)).accepted, 0);
    rig.clock.advance(const Duration(seconds: 1));
    expect((await rig.client.drain(DrainTrigger.background)).accepted, 1);
  });

  test(
    'an offline try sets no backoff so the next background pass tries again',
    () async {
      final rig = _Rig();
      final key = await rig.save('train');
      rig.server.online = false;
      await rig.client.drain(DrainTrigger.background);
      expect(rig.entry(key)['nextAttemptAtMs'], 0);
      rig.server.online = true;
      final result = await rig.client.drain(DrainTrigger.background);
      expect(result.accepted, 1);
    },
  );

  test('every trigger except background ignores backoff', () async {
    for (final trigger in [
      DrainTrigger.launch,
      DrainTrigger.tap,
      DrainTrigger.networkRestored,
      DrainTrigger.afterSend,
    ]) {
      final rig = _Rig();
      await rig.save('waiting');
      rig.server.setScript([
        {
          'respond': {
            'status': 500,
            'headers': <String, Object?>{},
            'body': '',
          },
        },
      ]);
      await rig.client.drain(DrainTrigger.tap);
      final result = await rig.client.drain(trigger);
      expect(result.accepted, 1, reason: trigger.name);
    }
  });

  test('a refusal resets the count of failures in a row', () async {
    final rig = _Rig();
    await rig.save('one');
    rig.clock.advance(const Duration(seconds: 1));
    await rig.save('two');
    rig.clock.advance(const Duration(seconds: 1));
    await rig.save('three');
    rig.server.setScript([
      {
        'respond': {'status': 500, 'headers': <String, Object?>{}, 'body': ''},
      },
      {
        'respond': {
          'status': 400,
          'headers': <String, Object?>{},
          'body': '{"refused":"no"}',
        },
      },
      {
        'respond': {'status': 500, 'headers': <String, Object?>{}, 'body': ''},
      },
    ]);
    final result = await rig.client.drain(DrainTrigger.tap);
    expect(result.stop, DrainStop.finished);
    expect(result.retryLater, 2);
    expect(result.refused, 1);
  });

  test('a note refused by the server becomes a refused receipt', () async {
    final rig = _Rig();
    final key = await rig.save('refuse me');
    rig.server.setScript([
      {
        'respond': {
          'status': 400,
          'headers': <String, Object?>{},
          'body': '{"refused":"no"}',
        },
      },
    ]);
    await rig.client.drain(DrainTrigger.tap);
    final receipts = await rig.client.receipts();
    expect(receipts.single.key, key);
    expect(receipts.single.state, ReceiptState.refused);
    expect(receipts.single.title, 'refuse me');
    expect(receipts.single.note, 'refuse me');
    expect(receipts.single.refusal, 'no');
  });

  test('a long refusal reason is cut before it is kept', () async {
    final rig = _Rig();
    await rig.save('refuse me');
    rig.server.setScript([
      {
        'respond': {
          'status': 400,
          'headers': <String, Object?>{},
          'body': jsonEncode({'refused': 'x' * 5000}),
        },
      },
    ]);
    await rig.client.drain(DrainTrigger.tap);
    final receipt = (await rig.client.receipts()).single;
    expect(receipt.refusal!.length, Protocol.refusalStoredReasonMaxLength);
  });

  test('a note whose body has gone is dropped and logged', () async {
    final rig = _Rig();
    final key = await rig.save('lost body');
    await rig.store.delete(Outbox.bodyStoreKey(key));
    final result = await rig.client.drain(DrainTrigger.tap);
    expect(result.stop, DrainStop.finished);
    expect(result.remaining, 0);
    expect(rig.server.requests, isEmpty);
    expect(
      rig.client.log.lines().any((line) => line.contains('no body')),
      isTrue,
    );
  });

  test('an automatic report is dropped once consent is gone', () async {
    final rig = _Rig();
    await rig.client.setCrashChoice(CrashChoice.always);
    final key = await rig.client.sendCrashAutomatically(
      const CrashInfo(errorType: 'StateError'),
    );
    expect(key, isNotNull);
    await rig.store.write(Protocol.storageCrashChoice, CrashChoice.never.name);
    final result = await rig.client.drain(DrainTrigger.tap);
    expect(rig.server.requests, isEmpty);
    expect(result.remaining, 0);
  });

  test('a pass with nowhere to send to makes no request', () async {
    final rig = _Rig();
    await rig.save('saved first');
    final client = testClient(
      store: rig.store,
      server: rig.server,
      clock: rig.clock,
      config: testConfig(endpoint: ''),
    );
    final result = await client.drain(DrainTrigger.tap);
    expect(result.stop, DrainStop.notConfigured);
    expect(result.remaining, 1);
    expect(rig.server.requests, isEmpty);
  });

  test('a request made during a pass is run as soon as it ends', () async {
    final rig = _Rig();
    await rig.save('first');
    rig.server.duringRequest = (_) async {
      await rig.save('second');
      await rig.client.drain(DrainTrigger.afterSend);
    };
    final result = await rig.client.drain(DrainTrigger.tap);
    expect(result.accepted, 2);
    expect(result.remaining, 0);
  });

  test('every step of a pass is written to the log', () async {
    final rig = _Rig();
    await rig.save('log me');
    await rig.client.drain(DrainTrigger.tap);
    final lines = rig.client.log.lines().join('\n');
    expect(lines, contains('POST /v1/reports'));
    expect(lines, contains('drain tap finished: accepted=1'));
  });
}

final class _ThrowingStore implements AudimusStore {
  _ThrowingStore(this._inner);

  final AudimusStore _inner;
  bool failReads = false;

  @override
  Future<String?> read(String key) async {
    if (failReads) {
      throw StateError('read failed');
    }
    return _inner.read(key);
  }

  @override
  Future<void> write(String key, String value) => _inner.write(key, value);

  @override
  Future<void> delete(String key) => _inner.delete(key);

  @override
  Future<List<String>> keysWithPrefix(String prefix) =>
      _inner.keysWithPrefix(prefix);
}
