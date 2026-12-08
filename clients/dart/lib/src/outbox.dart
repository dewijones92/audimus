import 'dart:convert';

import 'generated/protocol.g.dart';
import 'log_buffer.dart';
import 'mutex.dart';
import 'store.dart';
import 'text.dart';

enum OutboxKind { note, screenshot, diagnostics }

final class OutboxEntry {
  const OutboxEntry({
    required this.key,
    required this.kind,
    required this.path,
    required this.createdAtMs,
    required this.bodyBytes,
    this.parentKey,
    this.title,
    this.automatic = false,
    this.attempts = 0,
    this.offlineAttempts = 0,
    this.nextAttemptAtMs = 0,
    this.lastOutcome,
  });

  factory OutboxEntry.fromJson(Map<String, Object?> json) {
    final key = readString(json, 'key');
    final kindName = readString(json, 'kind');
    final path = readString(json, 'path');
    final createdAtMs = readInt(json, 'createdAtMs');
    final bodyBytes = readInt(json, 'bodyBytes');
    if (key == null ||
        kindName == null ||
        path == null ||
        createdAtMs == null ||
        bodyBytes == null) {
      throw FormatException('Outbox entry is missing a required field.', json);
    }
    return OutboxEntry(
      key: key,
      kind: OutboxKind.values.byName(kindName),
      path: path,
      createdAtMs: createdAtMs,
      bodyBytes: bodyBytes,
      parentKey: readString(json, 'parentKey'),
      title: readString(json, 'title'),
      automatic: json['automatic'] == true,
      attempts: readInt(json, 'attempts') ?? 0,
      offlineAttempts: readInt(json, 'offlineAttempts') ?? 0,
      nextAttemptAtMs: readInt(json, 'nextAttemptAtMs') ?? 0,
      lastOutcome: readString(json, 'lastOutcome'),
    );
  }

  final String key;
  final OutboxKind kind;
  final String path;
  final int createdAtMs;
  final int bodyBytes;
  final String? parentKey;
  final String? title;
  final bool automatic;
  final int attempts;
  final int offlineAttempts;
  final int nextAttemptAtMs;
  final String? lastOutcome;

  bool get isNote => kind == OutboxKind.note;

  bool isWaitingOut(int nowMs) => nextAttemptAtMs > nowMs;

  OutboxEntry afterFailure({
    required int nextAttemptAtMs,
    required String outcome,
  }) => _copy(
    attempts: attempts + 1,
    nextAttemptAtMs: nextAttemptAtMs,
    lastOutcome: outcome,
  );

  OutboxEntry afterOffline() =>
      _copy(offlineAttempts: offlineAttempts + 1, lastOutcome: 'offline');

  OutboxEntry _copy({
    int? attempts,
    int? offlineAttempts,
    int? nextAttemptAtMs,
    String? lastOutcome,
  }) => OutboxEntry(
    key: key,
    kind: kind,
    path: path,
    createdAtMs: createdAtMs,
    bodyBytes: bodyBytes,
    parentKey: parentKey,
    title: title,
    automatic: automatic,
    attempts: attempts ?? this.attempts,
    offlineAttempts: offlineAttempts ?? this.offlineAttempts,
    nextAttemptAtMs: nextAttemptAtMs ?? this.nextAttemptAtMs,
    lastOutcome: lastOutcome ?? this.lastOutcome,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'key': key,
    'kind': kind.name,
    'path': path,
    'createdAtMs': createdAtMs,
    'bodyBytes': bodyBytes,
    if (parentKey case final value?) 'parentKey': value,
    if (title case final value?) 'title': value,
    if (automatic) 'automatic': true,
    'attempts': attempts,
    'offlineAttempts': offlineAttempts,
    'nextAttemptAtMs': nextAttemptAtMs,
    if (lastOutcome case final value?) 'lastOutcome': value,
  };
}

final class Outbox {
  Outbox(this._store, this._log);

  final AudimusStore _store;
  final LogBuffer _log;
  final AsyncMutex _mutex = AsyncMutex();
  final Set<String> _claimed = <String>{};

  static String entryStoreKey(String key) =>
      '${Protocol.storageEntryPrefix}$key';

  static String bodyStoreKey(String key) => '${Protocol.storageBodyPrefix}$key';

  Future<List<OutboxEntry>> all() async {
    final entries = <OutboxEntry>[];
    for (final storeKey in await _store.keysWithPrefix(
      Protocol.storageEntryPrefix,
    )) {
      final raw = await _store.read(storeKey);
      if (raw == null) {
        continue;
      }
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, Object?>) {
          throw FormatException('Outbox entry is not an object.', raw);
        }
        entries.add(OutboxEntry.fromJson(decoded));
      } on Object catch (error) {
        _log.add(
          'outbox entry $storeKey is unreadable and was left in place: '
          '${error.runtimeType}',
        );
      }
    }
    return drainOrder(entries);
  }

  Future<bool> exists(String key) async =>
      await _store.read(entryStoreKey(key)) != null;

  Future<String?> readBody(String key) => _store.read(bodyStoreKey(key));

  Future<void> put(OutboxEntry entry, String body) => _mutex.run(() async {
    await _store.write(bodyStoreKey(entry.key), body);
    try {
      await _store.write(entryStoreKey(entry.key), jsonEncode(entry.toJson()));
    } on Object {
      await _quietly(() => _store.delete(bodyStoreKey(entry.key)));
      rethrow;
    }
  });

  Future<void> update(OutboxEntry entry) => _mutex.run(() async {
    if (await exists(entry.key)) {
      await _store.write(entryStoreKey(entry.key), jsonEncode(entry.toJson()));
    }
  });

  Future<void> remove(String key) => _mutex.run(() => _delete(key));

  Future<String?> claim(String key) => _mutex.run(() async {
    if (_claimed.contains(key) || !await exists(key)) {
      return null;
    }
    final body = await readBody(key);
    if (body == null) {
      return null;
    }
    _claimed.add(key);
    return body;
  });

  void release(String key) => _claimed.remove(key);

  Future<bool> removeUnclaimed(String key) => _mutex.run(() async {
    if (_claimed.contains(key) || !await exists(key)) {
      return false;
    }
    await _delete(key);
    return true;
  });

  Future<bool> removeNoteWithChildren(String key, Iterable<String> childKeys) =>
      _mutex.run(() async {
        if (_claimed.contains(key) || !await exists(key)) {
          return false;
        }
        for (final child in childKeys) {
          if (!_claimed.contains(child)) {
            await _delete(child);
          }
        }
        await _delete(key);
        return true;
      });

  Future<int> purgeAutomatic() async {
    var removed = 0;
    for (final entry in await all()) {
      if (entry.automatic && await removeUnclaimed(entry.key)) {
        removed++;
      }
    }
    return removed;
  }

  Future<void> _delete(String key) async {
    await _store.delete(entryStoreKey(key));
    await _quietly(() => _store.delete(bodyStoreKey(key)));
  }

  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      _log.add('outbox clean-up failed: ${error.runtimeType}');
    }
  }

  static List<OutboxEntry> drainOrder(List<OutboxEntry> entries, {int? nowMs}) {
    int rank(OutboxEntry entry) =>
        nowMs != null && entry.isWaitingOut(nowMs) ? 1 : 0;
    final ordered = List<OutboxEntry>.of(entries)..sort((a, b) {
      if (a.isNote != b.isNote) {
        return a.isNote ? -1 : 1;
      }
      if (rank(a) != rank(b)) {
        return rank(a).compareTo(rank(b));
      }
      if (a.createdAtMs != b.createdAtMs) {
        return b.createdAtMs.compareTo(a.createdAtMs);
      }
      return compareCodePoints(a.key, b.key);
    });
    return ordered;
  }
}
