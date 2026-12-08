import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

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

Future<AudimusClient> _open(MemoryStore store, {FakeServer? server}) async =>
    testClient(
      store: store,
      server: server ?? FakeServer(),
      clock: FakeClock(),
    );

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
      expect(client.log.lines().any((line) => line.contains('ak_bad')), isTrue);
    });

    test('writes the marker last, and does nothing the second time', () async {
      final store = MemoryStore();
      await store.write(
        '${Protocol.storageOutboxPrefix}ak_old',
        _oldEntry(key: 'ak_old', body: _oldBody('ak_old')),
      );
      final first = await _open(store);
      await first.waitingCount();
      expect(
        store.snapshot[Protocol.storageLayoutKey],
        '${Protocol.storageLayoutVersion}',
      );

      await store.write(
        '${Protocol.storageOutboxPrefix}ak_late',
        _oldEntry(key: 'ak_late', body: _oldBody('ak_late')),
      );
      final second = await _open(store);
      expect(await second.waitingCount(), 1);
      expect(
        store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_late'),
        isTrue,
      );
    });

    test('a store that is already current is left alone', () async {
      final store = MemoryStore();
      final client = await _open(store);
      await client.waitingCount();
      expect(store.snapshot.keys, [Protocol.storageLayoutKey]);
    });
  });
}
