import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

Receipt _receipt(
  String key, {
  ReceiptState state = ReceiptState.checking,
  int createdAtMs = 1000,
  String? shippedIn,
}) => Receipt(
  key: key,
  state: state,
  createdAtMs: createdAtMs,
  reportId: 'r-$key',
  shippedIn: shippedIn,
);

void main() {
  const strings = AudimusStringsEn();

  group('receiptLine', () {
    test('says something different for every state', () {
      final lines = {
        for (final state in ReceiptState.values)
          receiptLine(strings, _receipt('k', state: state, shippedIn: '2.0')),
      };
      expect(lines.length, ReceiptState.values.length);
    });

    test('uses the shipped wording with the version when there is one', () {
      expect(
        receiptLine(
          strings,
          _receipt('k', state: ReceiptState.shipped, shippedIn: '2.0.1'),
        ),
        strings.receiptShipped(version: '2.0.1'),
      );
    });

    test('does not double the v on a version that already has one', () {
      expect(
        receiptLine(
          strings,
          _receipt('k', state: ReceiptState.shipped, shippedIn: 'v2.0.1'),
        ),
        strings.receiptShipped(version: '2.0.1'),
      );
    });

    test('falls back to the live wording when no version is known', () {
      expect(
        receiptLine(strings, _receipt('k', state: ReceiptState.shipped)),
        strings.receiptLive,
      );
      expect(
        receiptLine(
          strings,
          _receipt('k', state: ReceiptState.shipped, shippedIn: '  '),
        ),
        strings.receiptLive,
      );
    });
  });

  group('normaliseVersion', () {
    test('strips one leading v or V and nothing else', () {
      expect(normaliseVersion('v1.2'), '1.2');
      expect(normaliseVersion('V1.2'), '1.2');
      expect(normaliseVersion('1.2'), '1.2');
      expect(normaliseVersion('v'), 'v');
      expect(normaliseVersion(' v1 '), '1');
    });
  });

  group('withStatus', () {
    Receipt apply(
      ReceiptStatus status, {
      String? url,
      int? number,
      String? shipped,
    }) => _receipt('k').withStatus(
      StatusReply(
        status: status,
        issueUrl: url,
        issueNumber: number,
        shippedIn: shipped,
      ),
    );

    test('queued, held and unknown all read as being checked', () {
      for (final status in [
        ReceiptStatus.queued,
        ReceiptStatus.held,
        ReceiptStatus.unknown,
      ]) {
        expect(apply(status).state, ReceiptState.checking, reason: status.name);
      }
    });

    test('live and shipped map to themselves', () {
      expect(apply(ReceiptStatus.live).state, ReceiptState.live);
      expect(apply(ReceiptStatus.shipped).state, ReceiptState.shipped);
    });

    test('keeps what it already knew when the reply leaves it out', () {
      final first = apply(ReceiptStatus.live, url: 'https://x/1', number: 1);
      final second = first.withStatus(
        const StatusReply(status: ReceiptStatus.shipped, shippedIn: '3.0'),
      );
      expect(second.issueUrl, 'https://x/1');
      expect(second.issueNumber, 1);
      expect(second.shippedIn, '3.0');
    });

    test('only checking and live are still open', () {
      expect(_receipt('k', state: ReceiptState.checking).isOpen, isTrue);
      expect(_receipt('k', state: ReceiptState.live).isOpen, isTrue);
      expect(_receipt('k', state: ReceiptState.shipped).isOpen, isFalse);
      expect(_receipt('k', state: ReceiptState.refused).isOpen, isFalse);
      expect(_receipt('k', state: ReceiptState.waiting).isOpen, isFalse);
    });
  });

  group('Receipt JSON', () {
    test('survives a round trip', () {
      const original = Receipt(
        key: 'k',
        state: ReceiptState.live,
        createdAtMs: 5,
        reportId: 'r1',
        title: 'T',
        issueUrl: 'https://x/2',
        issueNumber: 2,
        shippedIn: '1.0',
      );
      final copy = Receipt.fromJson(
        jsonDecode(jsonEncode(original.toJson())) as Map<String, Object?>,
      );
      expect(copy.toJson(), original.toJson());
    });

    test('an unknown state from a newer version reads as being checked', () {
      final receipt = Receipt.fromJson({
        'key': 'k',
        'createdAtMs': 1,
        'state': 'teleported',
      });
      expect(receipt.state, ReceiptState.checking);
    });

    test('refuses a receipt with no key', () {
      expect(() => Receipt.fromJson({'createdAtMs': 1}), throwsFormatException);
    });
  });

  group('ReceiptBook', () {
    test('keeps only the newest up to the limit', () async {
      final book = ReceiptBook(MemoryStore(), LogBuffer());
      for (var index = 0; index < Protocol.storageReceiptsKeep + 10; index++) {
        await book.upsert(_receipt('k$index', createdAtMs: index));
      }
      final all = await book.load();
      expect(all.length, Protocol.storageReceiptsKeep);
      expect(all.first.key, 'k${Protocol.storageReceiptsKeep + 9}');
      expect(all.last.key, 'k10');
    });

    test('replaces a receipt with the same key', () async {
      final book = ReceiptBook(MemoryStore(), LogBuffer());
      await book.upsert(_receipt('k'));
      await book.upsert(_receipt('k', state: ReceiptState.live));
      final all = await book.load();
      expect(all.length, 1);
      expect(all.single.state, ReceiptState.live);
    });

    test('finds a receipt by key', () async {
      final book = ReceiptBook(MemoryStore(), LogBuffer());
      await book.upsert(_receipt('k'));
      expect((await book.find('k'))?.key, 'k');
      expect(await book.find('nope'), isNull);
    });

    test('many updates at once all land', () async {
      final book = ReceiptBook(MemoryStore(), LogBuffer());
      await Future.wait([
        for (var index = 0; index < 25; index++)
          book.upsert(_receipt('k$index', createdAtMs: index)),
      ]);
      expect((await book.load()).length, 25);
    });

    test('unreadable stored receipts are logged and ignored', () async {
      final store = MemoryStore();
      await store.write(Protocol.storageReceipts, '{not json');
      final log = LogBuffer();
      final book = ReceiptBook(store, log);
      expect(await book.load(), isEmpty);
      expect(log.lines().single, contains('unreadable'));
    });

    test('skips an entry that is not an object', () async {
      final store = MemoryStore();
      await store.write(
        Protocol.storageReceipts,
        jsonEncode([
          1,
          {'key': 'k', 'createdAtMs': 3, 'state': 'live'},
        ]),
      );
      final all = await ReceiptBook(store, LogBuffer()).load();
      expect(all.single.key, 'k');
    });
  });
}
