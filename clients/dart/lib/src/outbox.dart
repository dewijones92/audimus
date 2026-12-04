import 'dart:convert';

import 'generated/protocol.g.dart';
import 'log_buffer.dart';
import 'store.dart';
import 'text.dart';

enum OutboxKind { note, screenshot, diagnostics }

final class OutboxEntry {
  const OutboxEntry({
    required this.key,
    required this.kind,
    required this.path,
    required this.body,
    required this.createdAtMs,
    this.parentKey,
    this.title,
    this.attempts = 0,
    this.offlineAttempts = 0,
    this.nextAttemptAtMs = 0,
    this.lastOutcome,
  });

  factory OutboxEntry.fromJson(Map<String, Object?> json) {
    final key = readString(json, 'key');
    final kindName = readString(json, 'kind');
    final path = readString(json, 'path');
    final body = readString(json, 'body');
    final createdAtMs = readInt(json, 'createdAtMs');
    if (key == null ||
        kindName == null ||
        path == null ||
        body == null ||
        createdAtMs == null) {
      throw FormatException('Outbox entry is missing a required field.', json);
    }
    return OutboxEntry(
      key: key,
      kind: OutboxKind.values.byName(kindName),
      path: path,
      body: body,
      createdAtMs: createdAtMs,
      parentKey: readString(json, 'parentKey'),
      title: readString(json, 'title'),
      attempts: readInt(json, 'attempts') ?? 0,
      offlineAttempts: readInt(json, 'offlineAttempts') ?? 0,
      nextAttemptAtMs: readInt(json, 'nextAttemptAtMs') ?? 0,
      lastOutcome: readString(json, 'lastOutcome'),
    );
  }

  final String key;
  final OutboxKind kind;
  final String path;
  final String body;
  final int createdAtMs;
  final String? parentKey;
  final String? title;
  final int attempts;
  final int offlineAttempts;
  final int nextAttemptAtMs;
  final String? lastOutcome;

  bool get isNote => kind == OutboxKind.note;

  int get bytes => utf8.encode(body).length;

  OutboxEntry afterFailure({
    required int nextAttemptAtMs,
    required String outcome,
  }) => OutboxEntry(
    key: key,
    kind: kind,
    path: path,
    body: body,
    createdAtMs: createdAtMs,
    parentKey: parentKey,
    title: title,
    attempts: attempts + 1,
    offlineAttempts: offlineAttempts,
    nextAttemptAtMs: nextAttemptAtMs,
    lastOutcome: outcome,
  );

  OutboxEntry afterOffline() => OutboxEntry(
    key: key,
    kind: kind,
    path: path,
    body: body,
    createdAtMs: createdAtMs,
    parentKey: parentKey,
    title: title,
    attempts: attempts,
    offlineAttempts: offlineAttempts + 1,
    nextAttemptAtMs: nextAttemptAtMs,
    lastOutcome: 'offline',
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'key': key,
    'kind': kind.name,
    'path': path,
    'body': body,
    'createdAtMs': createdAtMs,
    if (parentKey case final value?) 'parentKey': value,
    if (title case final value?) 'title': value,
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

  Future<List<OutboxEntry>> all() async {
    final entries = <OutboxEntry>[];
    for (final storeKey in await _store.keysWithPrefix(
      Protocol.storageOutboxPrefix,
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

  Future<void> put(OutboxEntry entry) => _store.write(
    '${Protocol.storageOutboxPrefix}${entry.key}',
    jsonEncode(entry.toJson()),
  );

  Future<void> remove(String key) =>
      _store.delete('${Protocol.storageOutboxPrefix}$key');

  static List<OutboxEntry> drainOrder(List<OutboxEntry> entries) {
    final ordered = List<OutboxEntry>.of(entries)..sort((a, b) {
      if (a.isNote != b.isNote) {
        return a.isNote ? -1 : 1;
      }
      if (a.createdAtMs != b.createdAtMs) {
        return b.createdAtMs.compareTo(a.createdAtMs);
      }
      return compareCodePoints(a.key, b.key);
    });
    return ordered;
  }
}
