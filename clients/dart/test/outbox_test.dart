import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

OutboxEntry _entry(
  String key, {
  OutboxKind kind = OutboxKind.note,
  int createdAtMs = 1000,
  String? parentKey,
}) => OutboxEntry(
  key: key,
  kind: kind,
  path:
      kind == OutboxKind.note
          ? Protocol.pathsReports
          : Protocol.pathsAttachments,
  body: '{"k":"$key"}',
  createdAtMs: createdAtMs,
  parentKey: parentKey,
  title: 'Title $key',
);

void main() {
  group('OutboxEntry', () {
    test('survives a round trip through JSON', () {
      final entry = _entry(
        'ak_a',
        parentKey: 'ak_p',
        kind: OutboxKind.diagnostics,
      ).afterFailure(nextAttemptAtMs: 5000, outcome: 'serverError');
      final copy = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(entry.toJson())) as Map<String, Object?>,
      );
      expect(copy.key, 'ak_a');
      expect(copy.kind, OutboxKind.diagnostics);
      expect(copy.parentKey, 'ak_p');
      expect(copy.title, 'Title ak_a');
      expect(copy.attempts, 1);
      expect(copy.nextAttemptAtMs, 5000);
      expect(copy.lastOutcome, 'serverError');
    });

    test('an offline try is counted apart and sets no backoff', () {
      final entry = _entry('ak_a').afterOffline().afterOffline();
      expect(entry.attempts, 0);
      expect(entry.offlineAttempts, 2);
      expect(entry.nextAttemptAtMs, 0);
      expect(entry.lastOutcome, 'offline');
    });

    test('a failure counts as an attempt', () {
      final entry = _entry('ak_a')
          .afterFailure(nextAttemptAtMs: 1, outcome: 'noAnswer')
          .afterFailure(nextAttemptAtMs: 2, outcome: 'noAnswer');
      expect(entry.attempts, 2);
      expect(entry.offlineAttempts, 0);
    });

    test('reports its size in bytes, not characters', () {
      const entry = OutboxEntry(
        key: 'k',
        kind: OutboxKind.note,
        path: '/p',
        body: '\u{1F389}',
        createdAtMs: 0,
      );
      expect(entry.bytes, 4);
    });

    test('refuses an entry with a missing field', () {
      expect(() => OutboxEntry.fromJson({'key': 'k'}), throwsFormatException);
    });
  });

  group('Outbox', () {
    test('stores each entry under the prefixed key', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, LogBuffer());
      await outbox.put(_entry('ak_one'));
      expect(store.snapshot.keys, ['${Protocol.storageOutboxPrefix}ak_one']);
      await outbox.remove('ak_one');
      expect(store.snapshot, isEmpty);
    });

    test('writing the same key again replaces the entry', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, LogBuffer());
      await outbox.put(_entry('ak_one'));
      await outbox.put(_entry('ak_one').afterOffline());
      final all = await outbox.all();
      expect(all.length, 1);
      expect(all.single.offlineAttempts, 1);
    });

    test('an unreadable entry is logged and left in place', () async {
      final store = MemoryStore();
      final log = LogBuffer();
      final outbox = Outbox(store, log);
      await outbox.put(_entry('ak_good'));
      await store.write('${Protocol.storageOutboxPrefix}ak_bad', 'not json');
      await store.write('${Protocol.storageOutboxPrefix}ak_odd', '[1,2]');
      final all = await outbox.all();
      expect(all.map((entry) => entry.key), ['ak_good']);
      expect(
        store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_bad'),
        isTrue,
      );
      expect(
        store.snapshot.containsKey('${Protocol.storageOutboxPrefix}ak_odd'),
        isTrue,
      );
      expect(
        log.lines().where((line) => line.contains('unreadable')).length,
        2,
      );
    });

    test('ignores keys that are not outbox entries', () async {
      final store = MemoryStore();
      await store.write(Protocol.storageReceipts, '[]');
      expect(await Outbox(store, LogBuffer()).all(), isEmpty);
    });
  });

  group('drainOrder', () {
    test('puts notes before attachments', () {
      final ordered = Outbox.drainOrder([
        _entry(
          'ak_a.s1',
          kind: OutboxKind.screenshot,
          parentKey: 'ak_a',
          createdAtMs: 9000,
        ),
        _entry('ak_a', createdAtMs: 1000),
      ]);
      expect(ordered.map((entry) => entry.key), ['ak_a', 'ak_a.s1']);
    });

    test('puts the newest first within each group', () {
      final ordered = Outbox.drainOrder([
        _entry('ak_old', createdAtMs: 1000),
        _entry('ak_new', createdAtMs: 3000),
        _entry('ak_mid', createdAtMs: 2000),
        _entry(
          'ak_mid.d',
          kind: OutboxKind.diagnostics,
          parentKey: 'ak_mid',
          createdAtMs: 2000,
        ),
        _entry(
          'ak_new.d',
          kind: OutboxKind.diagnostics,
          parentKey: 'ak_new',
          createdAtMs: 3000,
        ),
      ]);
      expect(ordered.map((entry) => entry.key), [
        'ak_new',
        'ak_mid',
        'ak_old',
        'ak_new.d',
        'ak_mid.d',
      ]);
    });

    test('breaks a tie by key so the order is the same everywhere', () {
      final ordered = Outbox.drainOrder([
        _entry('ak_b', createdAtMs: 1000),
        _entry('ak_a', createdAtMs: 1000),
      ]);
      expect(ordered.map((entry) => entry.key), ['ak_a', 'ak_b']);
    });

    test('does not change the list it is given', () {
      final original = [
        _entry('ak_a', createdAtMs: 1),
        _entry('ak_b', createdAtMs: 2),
      ];
      Outbox.drainOrder(original);
      expect(original.map((entry) => entry.key), ['ak_a', 'ak_b']);
    });
  });
}
