import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:flutter_test/flutter_test.dart';

const String _entryPrefix = Protocol.storageEntryPrefix;
const String _receiptPrefix = Protocol.storageReceiptPrefix;

void runStoreContract(String name, Future<AudimusStore> Function() create) {
  group('$name store contract', () {
    late AudimusStore store;

    setUp(() async {
      store = await create();
    });

    test('reads back what was written and null for a missing key', () async {
      const key = '${_receiptPrefix}one';
      expect(await store.read(key), isNull);
      await store.write(key, '[1]');
      expect(await store.read(key), '[1]');
    });

    test('a second write replaces the first', () async {
      await store.write('k', 'one');
      await store.write('k', 'two');
      expect(await store.read('k'), 'two');
    });

    test('delete removes a key and a missing key is harmless', () async {
      await store.write('k', 'v');
      await store.delete('k');
      await store.delete('k');
      expect(await store.read('k'), isNull);
    });

    test('keysWithPrefix is sorted and ignores other keys', () async {
      await store.write('${_entryPrefix}b', '1');
      await store.write('${_entryPrefix}a', '1');
      await store.write('${_receiptPrefix}a', '1');
      expect(await store.keysWithPrefix(_entryPrefix), [
        '${_entryPrefix}a',
        '${_entryPrefix}b',
      ]);
      expect(await store.keysWithPrefix('nothing.'), isEmpty);
    });

    test('keys with awkward characters survive a round trip', () async {
      const key = '${_entryPrefix}ak_A/b c%20é.s1';
      await store.write(key, 'value');
      expect(await store.read(key), 'value');
      expect(await store.keysWithPrefix(_entryPrefix), [key]);
    });

    test('values with unicode and a screenshot-sized value survive', () async {
      final big = '中文😀' * 400000;
      await store.write('big', big);
      expect(await store.read('big'), big);
    });

    group('under a real client', () {
      const config = AudimusConfig(
        app: 'example-app',
        appVersion: '1.0.0',
        platform: ReportPlatform.android,
        endpoint: 'https://feedback.example.test',
        githubRepo: 'example-org/example-app',
      );

      Future<TransportResponse> accept(TransportRequest request) async =>
          TransportResponse(
            status: 201,
            body: jsonEncode({'id': 'r1', 'status': 'queued'}),
          );

      AudimusClient clientOn(AudimusStore on) => AudimusClient(
        config: config,
        store: on,
        send: accept,
        gzip: (bytes) => bytes,
      );

      test(
        'a saved note is stored in the current layout and marks the store',
        () async {
          final client = clientOn(store);
          final sheet = (await client.openSheet()).withNote('a note to keep');
          final saved = await client.submit(sheet);

          expect(
            await store.read(Protocol.storageLayoutKey),
            '${Protocol.storageLayoutVersion}',
          );
          expect(
            await store.keysWithPrefix(_entryPrefix),
            contains('$_entryPrefix${saved.key}'),
          );
          expect(
            await store.keysWithPrefix(Protocol.storageBodyPrefix),
            contains('${Protocol.storageBodyPrefix}${saved.key}'),
          );
          expect(
            await store.keysWithPrefix(Protocol.storageOutboxPrefix),
            isEmpty,
          );
          expect(await client.waitingCount(), 1);
          await client.dispose();
        },
      );

      test('what was saved survives a client that starts afresh', () async {
        final first = clientOn(store);
        final sheet = (await first.openSheet()).withNote('still here');
        await first.submit(sheet);
        await first.dispose();

        final second = clientOn(store);
        expect(await second.waitingCount(), 1);
        await second.dispose();
      });

      test('an accepted report leaves a receipt and no entry', () async {
        final client = clientOn(store);
        final sheet = (await client.openSheet()).withNote('send me');
        final saved = await client.submit(sheet);
        final drained = await client.drain(DrainTrigger.afterSend);

        expect(drained.accepted, 1);
        expect(await store.keysWithPrefix(_entryPrefix), isEmpty);
        expect(
          await store.keysWithPrefix(_receiptPrefix),
          contains('$_receiptPrefix${saved.key}'),
        );
        await client.dispose();
      });
    });
  });
}
