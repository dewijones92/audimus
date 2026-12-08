import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

final class _FailingStore implements AudimusStore {
  _FailingStore(this.inner);

  final MemoryStore inner;
  bool Function(String key)? failWriteWhen;
  bool Function(String key)? failDeleteWhen;

  Map<String, String> get snapshot => inner.snapshot;

  @override
  Future<String?> read(String key) => inner.read(key);

  @override
  Future<void> write(String key, String value) async {
    if (failWriteWhen?.call(key) ?? false) {
      throw StateError('the disk is full');
    }
    await inner.write(key, value);
  }

  @override
  Future<void> delete(String key) async {
    if (failDeleteWhen?.call(key) ?? false) {
      throw StateError('the disk refused the delete');
    }
    await inner.delete(key);
  }

  @override
  Future<List<String>> keysWithPrefix(String prefix) =>
      inner.keysWithPrefix(prefix);
}

String _oldEntry({
  required String key,
  required String body,
  String kind = 'note',
  String path = '/v1/reports',
  int createdAtMs = 1000,
  Map<String, Object?> more = const {},
}) => jsonEncode(<String, Object?>{
  'key': key,
  'kind': kind,
  'path': path,
  'body': body,
  'createdAtMs': createdAtMs,
  ...more,
});

String _oldBody(String key, {bool automatic = false}) => canonicalJson({
  'idempotencyKey': key,
  'automatic': automatic,
  'note': 'From the old layout',
});

String _newEntry(String key, {int attempts = 0, int bodyBytes = 10}) =>
    jsonEncode(<String, Object?>{
      'key': key,
      'kind': 'note',
      'path': '/v1/reports',
      'createdAtMs': 1000,
      'bodyBytes': bodyBytes,
      'attempts': attempts,
    });

Future<AudimusClient> _open(AudimusStore store, {FakeServer? server}) async =>
    testClient(
      store: store,
      server: server ?? FakeServer(),
      clock: FakeClock(),
    );

bool _mentions(AudimusClient client, String text) =>
    client.log.lines().any((line) => line.contains(text));

void main() {
  group('moving from the first layout', () {
    test('splits an old entry into metadata and body', () async {
      final store = MemoryStore();
      final body = _oldBody('ak_old');
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_old',
        _oldEntry(key: 'ak_old', body: body, more: {'attempts': 2}),
      );
      final client = await _open(store);
      expect(await client.waitingCount(), 1);

      expect(store.snapshot[Outbox.bodyStoreKey('ak_old')], body);
      final entry =
          jsonDecode(store.snapshot[Outbox.entryStoreKey('ak_old')]!)
              as Map<String, Object?>;
      expect(entry['attempts'], 2);
      expect(entry['bodyBytes'], utf8.encode(body).length);
      expect(entry.containsKey('body'), isFalse);
      expect(
        store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_old'),
        isFalse,
      );
    });

    test('an old entry is still sent, once, with the same bytes', () async {
      final store = MemoryStore();
      final server = FakeServer();
      final body = _oldBody('ak_old');
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_old',
        _oldEntry(key: 'ak_old', body: body),
      );
      final client = await _open(store, server: server);
      await client.drain(DrainTrigger.launch);
      expect(server.reports, {'ak_old': body});
      expect(await client.waitingCount(), 0);
    });

    test('an old automatic report is recognised from its body', () async {
      final store = MemoryStore();
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_auto',
        _oldEntry(key: 'ak_auto', body: _oldBody('ak_auto', automatic: true)),
      );
      final client = await _open(store);
      await client.waitingCount();
      final entry =
          jsonDecode(store.snapshot[Outbox.entryStoreKey('ak_auto')]!)
              as Map<String, Object?>;
      expect(entry['automatic'], true);
    });

    test('moves old receipts one to a key', () async {
      final store = MemoryStore();
      await store.write(
        Protocol.storageReceipts,
        jsonEncode([
          {'key': 'ak_one', 'createdAtMs': 1, 'state': 'live'},
          {'key': 'ak_two', 'createdAtMs': 2, 'state': 'shipped'},
        ]),
      );
      final client = await _open(store);
      final receipts = await client.receipts();
      expect(receipts.map((receipt) => receipt.key), ['ak_two', 'ak_one']);
      expect(store.snapshot.containsKey(Protocol.storageReceipts), isFalse);
      expect(
        store.snapshot.containsKey(ReceiptBook.storeKey('ak_one')),
        isTrue,
      );
    });

    test('one bad old receipt does not stop the others moving', () async {
      final store = MemoryStore();
      await store.write(
        Protocol.storageReceipts,
        jsonEncode([
          5,
          {'key': 'ak_good', 'createdAtMs': 1, 'state': 'live'},
        ]),
      );
      final client = await _open(store);
      expect((await client.receipts()).single.key, 'ak_good');
      expect(_mentions(client, '1 old receipt(s) could not be read'), isTrue);
      expect(store.snapshot.containsKey(Protocol.storageReceipts), isFalse);
    });

    test('an old entry that cannot be read is left where it was', () async {
      final store = MemoryStore();
      await store.write('${Protocol.storageOutboxPrefix}ak_bad', '{not json');
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_ok',
        _oldEntry(key: 'ak_ok', body: _oldBody('ak_ok')),
      );
      final client = await _open(store);
      expect(await client.waitingCount(), 1);
      expect(
        store.snapshot['${Protocol.storageOutboxPrefix}ak_bad'],
        '{not json',
      );
      expect(_mentions(client, 'ak_bad'), isTrue);
      expect(
        store.snapshot[Protocol.storageLayoutKey],
        '${Protocol.storageLayoutVersion}',
      );
    });

    test('an old receipt list that is not JSON is left in place', () async {
      final store = MemoryStore();
      await store.write(Protocol.storageReceipts, '{not json');
      final client = await _open(store);
      await client.receipts();
      expect(store.snapshot[Protocol.storageReceipts], '{not json');
      expect(_mentions(client, 'left in place'), isTrue);
      expect(
        store.snapshot[Protocol.storageLayoutKey],
        '${Protocol.storageLayoutVersion}',
      );
    });

    test('a store that is already current is left alone', () async {
      final store = MemoryStore();
      final client = await _open(store);
      await client.waitingCount();
      expect(store.snapshot.keys, [Protocol.storageLayoutKey]);
    });
  });

  group('a move that fails part of the way', () {
    test('a failed write keeps the old key and the marker, and the next start '
        'finishes the move', () async {
      final store = _FailingStore(MemoryStore());
      final body = _oldBody('ak_old');
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_old',
        _oldEntry(key: 'ak_old', body: body),
      );
      store.failWriteWhen =
          (key) =>
              key.startsWith(Protocol.storageEntryPrefix) ||
              key.startsWith(Protocol.storageBodyPrefix);

      final first = await _open(store);
      expect(await first.waitingCount(), 0);
      expect(store.snapshot.containsKey(Protocol.storageLayoutKey), isFalse);
      expect(
        store.snapshot['${Protocol.storageOutboxPrefix}ak_old'],
        isNotNull,
      );
      expect(_mentions(first, 'could not be moved'), isTrue);
      expect(_mentions(first, 'marker was not written'), isTrue);

      store.failWriteWhen = null;
      final second = await _open(store);
      expect(await second.waitingCount(), 1);
      expect(
        store.snapshot[Protocol.storageLayoutKey],
        '${Protocol.storageLayoutVersion}',
      );
      expect(
        store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_old'),
        isFalse,
      );
      expect(store.snapshot[Outbox.bodyStoreKey('ak_old')], body);
    });

    test('a failed write of just the entry leaves nothing behind once the '
        'move is finished', () async {
      final store = _FailingStore(MemoryStore());
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_old',
        _oldEntry(key: 'ak_old', body: _oldBody('ak_old')),
      );
      store.failWriteWhen =
          (key) => key.startsWith(Protocol.storageEntryPrefix);
      final first = await _open(store);
      await first.waitingCount();
      expect(store.snapshot.containsKey(Protocol.storageLayoutKey), isFalse);

      store.failWriteWhen = null;
      final second = await _open(store);
      expect(await second.waitingCount(), 1);
      expect(
        store.snapshot.keys.where(
          (key) => key.startsWith(Protocol.storageBodyPrefix),
        ),
        [Outbox.bodyStoreKey('ak_old')],
      );
    });

    test(
      'a failed delete of the old key stops the move without a marker',
      () async {
        final store = _FailingStore(MemoryStore());
        await store.write(
          '${Protocol.storageOutboxPrefix}ak_old',
          _oldEntry(key: 'ak_old', body: _oldBody('ak_old')),
        );
        store.failDeleteWhen =
            (key) => key.startsWith(Protocol.storageOutboxPrefix);
        final first = await _open(store);
        await first.waitingCount();
        expect(store.snapshot.containsKey(Protocol.storageLayoutKey), isFalse);

        store.failDeleteWhen = null;
        final second = await _open(store);
        expect(await second.waitingCount(), 1);
        expect(
          store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_old'),
          isFalse,
        );
      },
    );

    test('a failed receipt write keeps the whole old list and the marker '
        'unwritten', () async {
      final store = _FailingStore(MemoryStore());
      final list = jsonEncode([
        {'key': 'ak_one', 'createdAtMs': 1, 'state': 'live'},
        {'key': 'ak_two', 'createdAtMs': 2, 'state': 'shipped'},
      ]);
      await store.write(Protocol.storageReceipts, list);
      store.failWriteWhen =
          (key) => key.startsWith(Protocol.storageReceiptPrefix);

      final first = await _open(store);
      expect(await first.receipts(), isEmpty);
      expect(store.snapshot[Protocol.storageReceipts], list);
      expect(store.snapshot.containsKey(Protocol.storageLayoutKey), isFalse);

      store.failWriteWhen = null;
      final second = await _open(store);
      expect((await second.receipts()).length, 2);
      expect(store.snapshot.containsKey(Protocol.storageReceipts), isFalse);
      expect(
        store.snapshot[Protocol.storageLayoutKey],
        '${Protocol.storageLayoutVersion}',
      );
    });

    test(
      'a failed move of an entry does not touch the old receipts list',
      () async {
        final store = _FailingStore(MemoryStore());
        final list = jsonEncode([
          {'key': 'ak_one', 'createdAtMs': 1, 'state': 'live'},
        ]);
        await store.write(Protocol.storageReceipts, list);
        await store.write(
          '${Protocol.storageOutboxPrefix}ak_old',
          _oldEntry(key: 'ak_old', body: _oldBody('ak_old')),
        );
        store.failWriteWhen =
            (key) => key.startsWith(Protocol.storageEntryPrefix);
        final client = await _open(store);
        await client.waitingCount();
        expect(store.snapshot[Protocol.storageReceipts], list);
      },
    );
  });

  group('running the move again', () {
    test('an entry already in the new layout is not written over', () async {
      final store = MemoryStore();
      await store.write(
        Outbox.entryStoreKey('ak_old'),
        _newEntry('ak_old', attempts: 5),
      );
      await store.write(Outbox.bodyStoreKey('ak_old'), 'the newer body');
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_old',
        _oldEntry(key: 'ak_old', body: _oldBody('ak_old')),
      );
      final client = await _open(store);
      await client.waitingCount();

      final entry =
          jsonDecode(store.snapshot[Outbox.entryStoreKey('ak_old')]!)
              as Map<String, Object?>;
      expect(entry['attempts'], 5);
      expect(store.snapshot[Outbox.bodyStoreKey('ak_old')], 'the newer body');
      expect(
        store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_old'),
        isFalse,
      );
    });

    test('a note that was already delivered is not brought back', () async {
      final store = MemoryStore();
      await store.write(
        ReceiptBook.storeKey('ak_old'),
        jsonEncode({'key': 'ak_old', 'createdAtMs': 1, 'state': 'live'}),
      );
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_old',
        _oldEntry(key: 'ak_old', body: _oldBody('ak_old')),
      );
      final client = await _open(store);
      expect(await client.waitingCount(), 0);
      expect(
        store.snapshot.containsKey(Outbox.entryStoreKey('ak_old')),
        isFalse,
      );
      expect(
        store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_old'),
        isFalse,
      );
    });

    test('a receipt that already exists keeps its state', () async {
      final store = MemoryStore();
      await store.write(
        ReceiptBook.storeKey('ak_one'),
        jsonEncode({'key': 'ak_one', 'createdAtMs': 1, 'state': 'shipped'}),
      );
      await store.write(
        Protocol.storageReceipts,
        jsonEncode([
          {'key': 'ak_one', 'createdAtMs': 1, 'state': 'checking'},
        ]),
      );
      final client = await _open(store);
      final receipts = await client.receipts();
      expect(receipts.single.state, ReceiptState.shipped);
      expect(store.snapshot.containsKey(Protocol.storageReceipts), isFalse);
    });
  });

  group('notes written by a build that was rolled back to', () {
    test('are moved at the next start even though the marker says 2', () async {
      final store = MemoryStore();
      final first = await _open(store);
      await first.waitingCount();
      expect(
        store.snapshot[Protocol.storageLayoutKey],
        '${Protocol.storageLayoutVersion}',
      );

      final body = _oldBody('ak_late');
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_late',
        _oldEntry(key: 'ak_late', body: body),
      );
      await store.write(
        Protocol.storageReceipts,
        jsonEncode([
          {'key': 'ak_seen', 'createdAtMs': 3, 'state': 'live'},
        ]),
      );

      final second = await _open(store);
      expect(await second.waitingCount(), 1);
      expect(store.snapshot[Outbox.bodyStoreKey('ak_late')], body);
      expect(
        store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_late'),
        isFalse,
      );
      expect(
        (await second.receipts()).map((receipt) => receipt.key),
        containsAll(['ak_seen', 'ak_late']),
      );
      expect(store.snapshot.containsKey(Protocol.storageReceipts), isFalse);
    });

    test('a moved note is then sent with the same bytes', () async {
      final store = MemoryStore();
      await (await _open(store)).waitingCount();
      final body = _oldBody('ak_late');
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_late',
        _oldEntry(key: 'ak_late', body: body),
      );
      final server = FakeServer();
      final client = await _open(store, server: server);
      await client.drain(DrainTrigger.launch);
      expect(server.reports, {'ak_late': body});
    });
  });

  group('bodies with no entry', () {
    test(
      'are removed at the start, and a body with an entry is kept',
      () async {
        final store = MemoryStore();
        await store.write(Outbox.bodyStoreKey('ak_orphan'), 'left behind');
        await store.write(Outbox.bodyStoreKey('ak_kept'), 'still wanted');
        await store.write(
          Outbox.entryStoreKey('ak_kept'),
          _newEntry('ak_kept'),
        );
        final client = await _open(store);
        await client.waitingCount();
        expect(
          store.snapshot.containsKey(Outbox.bodyStoreKey('ak_orphan')),
          isFalse,
        );
        expect(store.snapshot[Outbox.bodyStoreKey('ak_kept')], 'still wanted');
      },
    );

    test('are kept when the entry is there but unreadable', () async {
      final store = MemoryStore();
      await store.write(Outbox.bodyStoreKey('ak_odd'), 'the body');
      await store.write(Outbox.entryStoreKey('ak_odd'), '{not json');
      final client = await _open(store);
      await client.waitingCount();
      expect(store.snapshot[Outbox.bodyStoreKey('ak_odd')], 'the body');
    });
  });
}
