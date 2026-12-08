import 'dart:convert';

import 'generated/protocol.g.dart';
import 'log_buffer.dart';
import 'outbox.dart';
import 'receipts.dart';
import 'store.dart';
import 'text.dart';

final class StorageMigration {
  StorageMigration(this._store, this._log);

  final AudimusStore _store;
  final LogBuffer _log;

  Future<void> ensureCurrent() async {
    final marker = await _store.read(Protocol.storageLayoutKey);
    final version = marker == null ? null : int.tryParse(marker);
    if (version != null && version >= Protocol.storageLayoutVersion) {
      return;
    }
    final entries = await _migrateOutbox();
    final receipts = await _migrateReceipts();
    await _store.write(
      Protocol.storageLayoutKey,
      '${Protocol.storageLayoutVersion}',
    );
    if (entries > 0 || receipts > 0) {
      _log.add(
        'storage moved to layout ${Protocol.storageLayoutVersion}: '
        'entries=$entries receipts=$receipts',
      );
    }
  }

  Future<int> _migrateOutbox() async {
    var moved = 0;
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
        await _store.write(Outbox.bodyStoreKey(key), body);
        await _store.write(
          Outbox.entryStoreKey(key),
          jsonEncode(entry.toJson()),
        );
        await _store.delete(storeKey);
        moved++;
      } on Object catch (error) {
        _log.add(
          'old outbox entry $storeKey is unreadable and was left in place: '
          '${error.runtimeType}',
        );
      }
    }
    return moved;
  }

  Future<int> _migrateReceipts() async {
    final raw = await _store.read(Protocol.storageReceipts);
    if (raw == null) {
      return 0;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (error) {
      _log.add(
        'old receipts are unreadable and were ignored: ${error.message}',
      );
      await _store.delete(Protocol.storageReceipts);
      return 0;
    }
    if (decoded is! List<Object?>) {
      _log.add('old receipts are not a list and were ignored');
      await _store.delete(Protocol.storageReceipts);
      return 0;
    }
    var moved = 0;
    for (final item in decoded) {
      try {
        if (item is! Map<String, Object?>) {
          throw FormatException('Receipt is not an object.', item);
        }
        final receipt = Receipt.fromJson(item);
        await _store.write(
          ReceiptBook.storeKey(receipt.key),
          jsonEncode(receipt.toJson()),
        );
        moved++;
      } on Object catch (error) {
        _log.add('an old receipt was ignored: ${error.runtimeType}');
      }
    }
    await _store.delete(Protocol.storageReceipts);
    return moved;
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
