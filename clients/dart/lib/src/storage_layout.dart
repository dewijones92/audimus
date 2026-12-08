import 'dart:convert';

import 'generated/protocol.g.dart';
import 'log_buffer.dart';
import 'outbox.dart';
import 'receipts.dart';
import 'store.dart';
import 'text.dart';

final class _Outcome {
  int entries = 0;
  int receipts = 0;
  int unreadable = 0;
  int orphanBodies = 0;
  bool stopped = false;
}

final class StorageMigration {
  StorageMigration(this._store, this._log);

  final AudimusStore _store;
  final LogBuffer _log;

  Future<void> ensureCurrent() async {
    final marker = await _store.read(Protocol.storageLayoutKey);
    final version = marker == null ? null : int.tryParse(marker);
    final current = version != null && version >= Protocol.storageLayoutVersion;
    final outcome = _Outcome();
    await _migrateOutbox(outcome);
    if (!outcome.stopped) {
      await _migrateReceipts(outcome);
    }
    if (!outcome.stopped) {
      await _sweepOrphanBodies(outcome);
    }
    if (outcome.stopped) {
      _log.add(
        'storage migration stopped on a failed write: the layout marker was '
        'not written and the rest will be tried again at the next start',
      );
      return;
    }
    if (!current) {
      await _store.write(
        Protocol.storageLayoutKey,
        '${Protocol.storageLayoutVersion}',
      );
    }
    if (outcome.entries > 0 ||
        outcome.receipts > 0 ||
        outcome.unreadable > 0 ||
        outcome.orphanBodies > 0) {
      _log.add(
        'storage moved to layout ${Protocol.storageLayoutVersion}: '
        'entries=${outcome.entries} receipts=${outcome.receipts} '
        'unreadable=${outcome.unreadable} '
        'orphanBodies=${outcome.orphanBodies}',
      );
    }
  }

  Future<void> _migrateOutbox(_Outcome outcome) async {
    for (final storeKey in await _store.keysWithPrefix(
      Protocol.storageOutboxPrefix,
    )) {
      final raw = await _store.read(storeKey);
      if (raw == null) {
        continue;
      }
      final old = _parseOldEntry(storeKey, raw);
      if (old == null) {
        outcome.unreadable++;
        continue;
      }
      try {
        if (await _alreadyMoved(old.key)) {
          await _store.delete(storeKey);
          _log.add(
            'old outbox entry $storeKey was already in the new layout: '
            'the old copy was dropped',
          );
          continue;
        }
        await _store.write(Outbox.bodyStoreKey(old.key), old.body);
        await _store.write(
          Outbox.entryStoreKey(old.key),
          jsonEncode(old.entry.toJson()),
        );
        await _store.delete(storeKey);
        outcome.entries++;
      } on Object catch (error) {
        _log.add(
          'old outbox entry $storeKey could not be moved: '
          '${error.runtimeType}',
        );
        outcome.stopped = true;
        return;
      }
    }
  }

  ({String key, String body, OutboxEntry entry})? _parseOldEntry(
    String storeKey,
    String raw,
  ) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) {
        throw FormatException('Outbox entry is not an object.', raw);
      }
      final key = readString(decoded, 'key');
      final body = readString(decoded, 'body');
      if (key == null || body == null) {
        throw FormatException('Outbox entry is missing a field.', raw);
      }
      final entry = OutboxEntry.fromJson(<String, Object?>{
        ...decoded,
        'bodyBytes': utf8.encode(body).length,
        if (_isAutomatic(body)) 'automatic': true,
      });
      return (key: key, body: body, entry: entry);
    } on Object catch (error) {
      _log.add(
        'old outbox entry $storeKey is unreadable and was left in place: '
        '${error.runtimeType}',
      );
      return null;
    }
  }

  Future<bool> _alreadyMoved(String key) async =>
      await _store.read(Outbox.entryStoreKey(key)) != null ||
      await _store.read(ReceiptBook.storeKey(key)) != null;

  Future<void> _migrateReceipts(_Outcome outcome) async {
    final raw = await _store.read(Protocol.storageReceipts);
    if (raw == null) {
      return;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (error) {
      _log.add(
        'old receipts are unreadable and were left in place: ${error.message}',
      );
      outcome.unreadable++;
      return;
    }
    if (decoded is! List<Object?>) {
      _log.add('old receipts are not a list and were left in place');
      outcome.unreadable++;
      return;
    }
    var dropped = 0;
    try {
      for (final item in decoded) {
        final receipt = _parseOldReceipt(item);
        if (receipt == null) {
          dropped++;
          continue;
        }
        if (await _store.read(ReceiptBook.storeKey(receipt.key)) != null) {
          continue;
        }
        await _store.write(
          ReceiptBook.storeKey(receipt.key),
          jsonEncode(receipt.toJson()),
        );
        outcome.receipts++;
      }
      await _store.delete(Protocol.storageReceipts);
    } on Object catch (error) {
      _log.add('old receipts could not be moved: ${error.runtimeType}');
      outcome.stopped = true;
      return;
    }
    if (dropped > 0) {
      _log.add(
        '$dropped old receipt(s) could not be read and went with the old list',
      );
      outcome.unreadable += dropped;
    }
  }

  Receipt? _parseOldReceipt(Object? item) {
    try {
      if (item is! Map<String, Object?>) {
        throw FormatException('Receipt is not an object.', item);
      }
      return Receipt.fromJson(item);
    } on Object catch (error) {
      _log.add('an old receipt was unreadable: ${error.runtimeType}');
      return null;
    }
  }

  Future<void> _sweepOrphanBodies(_Outcome outcome) async {
    for (final bodyKey in await _store.keysWithPrefix(
      Protocol.storageBodyPrefix,
    )) {
      final key = bodyKey.substring(Protocol.storageBodyPrefix.length);
      try {
        if (await _store.read(Outbox.entryStoreKey(key)) == null) {
          await _store.delete(bodyKey);
          outcome.orphanBodies++;
        }
      } on Object catch (error) {
        _log.add('orphan body $bodyKey was not removed: ${error.runtimeType}');
      }
    }
  }

  bool _isAutomatic(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, Object?> && decoded['automatic'] == true;
    } on FormatException {
      return false;
    }
  }
}
