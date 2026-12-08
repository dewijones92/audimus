import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

OutboxEntry _entry(
  String key, {
  OutboxKind kind = OutboxKind.note,
  int createdAtMs = 1000,
  int nextAttemptAtMs = 0,
  bool automatic = false,
  String? parentKey,
}) => OutboxEntry(
  key: key,
  kind: kind,
  path:
      kind == OutboxKind.note
          ? Protocol.pathsReports
          : Protocol.pathsAttachments,
  createdAtMs: createdAtMs,
  bodyBytes: 12,
  nextAttemptAtMs: nextAttemptAtMs,
  automatic: automatic,
  parentKey: parentKey,
  title: 'Title $key',
);

String _body(String key) => '{"k":"$key"}';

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
      expect(copy.bodyBytes, 12);
      expect(copy.automatic, isFalse);
      expect(copy.attempts, 1);
      expect(copy.nextAttemptAtMs, 5000);
      expect(copy.lastOutcome, 'serverError');
    });

    test('remembers that a report was automatic', () {
      final copy = OutboxEntry.fromJson(
        jsonDecode(jsonEncode(_entry('ak_a', automatic: true).toJson()))
            as Map<String, Object?>,
      );
      expect(copy.automatic, isTrue);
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

    test('knows whether it is waiting out a backoff', () {
      final entry = _entry('ak_a', nextAttemptAtMs: 5000);
      expect(entry.isWaitingOut(4999), isTrue);
      expect(entry.isWaitingOut(5000), isFalse);
    });

    test('refuses an entry with a missing field', () {
      expect(() => OutboxEntry.fromJson({'key': 'k'}), throwsFormatException);
    });
  });

  group('Outbox', () {
    test('keeps the details and the body under separate keys', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, LogBuffer());
      await outbox.put(_entry('ak_one'), _body('ak_one'));
      expect(store.snapshot.keys.toSet(), {
        '${Protocol.storageEntryPrefix}ak_one',
        '${Protocol.storageBodyPrefix}ak_one',
      });
      expect(await outbox.readBody('ak_one'), _body('ak_one'));
      await outbox.remove('ak_one');
      expect(store.snapshot, isEmpty);
    });

    test('a failed attempt rewrites only the details', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, LogBuffer());
      await outbox.put(_entry('ak_one'), _body('ak_one'));
      final bodyBefore = store.snapshot['${Protocol.storageBodyPrefix}ak_one'];
      await outbox.update(_entry('ak_one').afterOffline());
      final all = await outbox.all();
      expect(all.single.offlineAttempts, 1);
      expect(store.snapshot['${Protocol.storageBodyPrefix}ak_one'], bodyBefore);
    });

    test('an update after removal does not bring the entry back', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, LogBuffer());
      await outbox.put(_entry('ak_one'), _body('ak_one'));
      await outbox.remove('ak_one');
      await outbox.update(_entry('ak_one').afterOffline());
      expect(store.snapshot, isEmpty);
    });

    test('writing the same key again replaces the entry', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, LogBuffer());
      await outbox.put(_entry('ak_one'), _body('ak_one'));
      await outbox.put(_entry('ak_one').afterOffline(), _body('ak_one'));
      final all = await outbox.all();
      expect(all.length, 1);
      expect(all.single.offlineAttempts, 1);
    });

    test('exists says whether an entry is waiting', () async {
      final outbox = Outbox(MemoryStore(), LogBuffer());
      expect(await outbox.exists('ak_one'), isFalse);
      await outbox.put(_entry('ak_one'), _body('ak_one'));
      expect(await outbox.exists('ak_one'), isTrue);
    });

    test('an unreadable entry is logged and left in place', () async {
      final store = MemoryStore();
      final log = LogBuffer();
      final outbox = Outbox(store, log);
      await outbox.put(_entry('ak_good'), _body('ak_good'));
      await store.write('${Protocol.storageEntryPrefix}ak_bad', 'not json');
      await store.write('${Protocol.storageEntryPrefix}ak_odd', '[1,2]');
      final all = await outbox.all();
      expect(all.map((entry) => entry.key), ['ak_good']);
      expect(
        store.snapshot.containsKey('${Protocol.storageEntryPrefix}ak_bad'),
        isTrue,
      );
      expect(
        store.snapshot.containsKey('${Protocol.storageEntryPrefix}ak_odd'),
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
      await store.write('${Protocol.storageBodyPrefix}ak_orphan', '{}');
      expect(await Outbox(store, LogBuffer()).all(), isEmpty);
    });

    test('a claimed entry cannot be removed until it is released', () async {
      final outbox = Outbox(MemoryStore(), LogBuffer());
      await outbox.put(_entry('ak_one'), _body('ak_one'));
      expect(await outbox.claim('ak_one'), _body('ak_one'));
      expect(await outbox.claim('ak_one'), isNull);
      expect(await outbox.removeUnclaimed('ak_one'), isFalse);
      outbox.release('ak_one');
      expect(await outbox.removeUnclaimed('ak_one'), isTrue);
      expect(await outbox.exists('ak_one'), isFalse);
    });

    test('an entry with no body cannot be claimed', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, LogBuffer());
      await outbox.put(_entry('ak_one'), _body('ak_one'));
      await store.delete('${Protocol.storageBodyPrefix}ak_one');
      expect(await outbox.claim('ak_one'), isNull);
    });

    test('purging automatic reports leaves a person\'s own notes', () async {
      final outbox = Outbox(MemoryStore(), LogBuffer());
      await outbox.put(_entry('ak_mine'), _body('ak_mine'));
      await outbox.put(_entry('ak_crash', automatic: true), _body('ak_crash'));
      expect(await outbox.purgeAutomatic(), 1);
      expect((await outbox.all()).map((entry) => entry.key), ['ak_mine']);
    });

    test('purging automatic reports skips one that is being sent', () async {
      final outbox = Outbox(MemoryStore(), LogBuffer());
      await outbox.put(_entry('ak_crash', automatic: true), _body('ak_crash'));
      await outbox.claim('ak_crash');
      expect(await outbox.purgeAutomatic(), 0);
      expect(await outbox.exists('ak_crash'), isTrue);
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

    test('puts entries waiting out a backoff after those that are not', () {
      final ordered = Outbox.drainOrder([
        _entry('ak_new', createdAtMs: 3000, nextAttemptAtMs: 9000),
        _entry('ak_mid', createdAtMs: 2000, nextAttemptAtMs: 9000),
        _entry('ak_old', createdAtMs: 1000),
      ], nowMs: 5000);
      expect(ordered.map((entry) => entry.key), ['ak_old', 'ak_new', 'ak_mid']);
    });

    test('keeps notes ahead of attachments whatever the backoff', () {
      final ordered = Outbox.drainOrder([
        _entry(
          'ak_a.s1',
          kind: OutboxKind.screenshot,
          parentKey: 'ak_a',
          createdAtMs: 9000,
        ),
        _entry('ak_a', createdAtMs: 1000, nextAttemptAtMs: 9000),
      ], nowMs: 5000);
      expect(ordered.map((entry) => entry.key), ['ak_a', 'ak_a.s1']);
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
