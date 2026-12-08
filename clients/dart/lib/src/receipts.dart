import 'dart:convert';

import 'generated/models.g.dart';
import 'generated/protocol.g.dart';
import 'generated/strings.g.dart';
import 'log_buffer.dart';
import 'mutex.dart';
import 'store.dart';
import 'support_link.dart';
import 'text.dart';

enum ReceiptState { waiting, checking, live, shipped, closed, refused }

String? _usableIssueUrl(String? url) => usableSupportUrl(url)?.toString();

final class Receipt {
  const Receipt({
    required this.key,
    required this.state,
    required this.createdAtMs,
    this.reportId,
    this.title,
    this.issueUrl,
    this.issueNumber,
    this.shippedIn,
    this.note,
    this.refusal,
  });

  factory Receipt.fromJson(Map<String, Object?> json) {
    final key = readString(json, 'key');
    final createdAtMs = readInt(json, 'createdAtMs');
    if (key == null || createdAtMs == null) {
      throw FormatException('Receipt is missing a required field.', json);
    }
    final stateName = readString(json, 'state');
    return Receipt(
      key: key,
      state:
          ReceiptState.values.asNameMap()[stateName] ?? ReceiptState.checking,
      createdAtMs: createdAtMs,
      reportId: readString(json, 'reportId'),
      title: readString(json, 'title'),
      issueUrl: _usableIssueUrl(readString(json, 'issueUrl')),
      issueNumber: readInt(json, 'issueNumber'),
      shippedIn: readString(json, 'shippedIn'),
      note: readString(json, 'note'),
      refusal: readString(json, 'refusal'),
    );
  }

  final String key;
  final ReceiptState state;
  final int createdAtMs;
  final String? reportId;
  final String? title;
  final String? issueUrl;
  final int? issueNumber;
  final String? shippedIn;
  final String? note;
  final String? refusal;

  bool get isOpen =>
      state == ReceiptState.checking || state == ReceiptState.live;

  Receipt withState(ReceiptState next) => _copy(state: next);

  Receipt withStatus(StatusReply reply) {
    final next = switch (reply.status) {
      ReceiptStatus.queued || ReceiptStatus.held => ReceiptState.checking,
      ReceiptStatus.live => ReceiptState.live,
      ReceiptStatus.shipped => ReceiptState.shipped,
      ReceiptStatus.closed => ReceiptState.closed,
      ReceiptStatus.unknown => state,
    };
    return _copy(
      state: next,
      issueUrl: _usableIssueUrl(reply.issueUrl) ?? issueUrl,
      issueNumber: reply.issueNumber ?? issueNumber,
      shippedIn: reply.shippedIn ?? shippedIn,
    );
  }

  Receipt _copy({
    ReceiptState? state,
    String? issueUrl,
    int? issueNumber,
    String? shippedIn,
  }) => Receipt(
    key: key,
    state: state ?? this.state,
    createdAtMs: createdAtMs,
    reportId: reportId,
    title: title,
    issueUrl: issueUrl ?? this.issueUrl,
    issueNumber: issueNumber ?? this.issueNumber,
    shippedIn: shippedIn ?? this.shippedIn,
    note: note,
    refusal: refusal,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'key': key,
    'state': state.name,
    'createdAtMs': createdAtMs,
    if (reportId case final value?) 'reportId': value,
    if (title case final value?) 'title': value,
    if (issueUrl case final value?) 'issueUrl': value,
    if (issueNumber case final value?) 'issueNumber': value,
    if (shippedIn case final value?) 'shippedIn': value,
    if (note case final value?) 'note': value,
    if (refusal case final value?) 'refusal': value,
  };
}

int newestReceiptFirst(Receipt a, Receipt b) {
  if (a.createdAtMs != b.createdAtMs) {
    return b.createdAtMs.compareTo(a.createdAtMs);
  }
  return compareCodePoints(b.key, a.key);
}

String normaliseVersion(String version) {
  final trimmed = trimAscii(version);
  if (trimmed.length > 1 && (trimmed[0] == 'v' || trimmed[0] == 'V')) {
    return trimmed.substring(1);
  }
  return trimmed;
}

String receiptLine(AudimusStrings strings, Receipt receipt) {
  switch (receipt.state) {
    case ReceiptState.waiting:
      return strings.receiptWaiting;
    case ReceiptState.checking:
      return strings.receiptChecking;
    case ReceiptState.live:
      return strings.receiptLive;
    case ReceiptState.shipped:
      final version = receipt.shippedIn;
      if (version == null || trimAscii(version).isEmpty) {
        return strings.receiptLive;
      }
      return strings.receiptShipped(version: normaliseVersion(version));
    case ReceiptState.closed:
      return strings.receiptClosed;
    case ReceiptState.refused:
      return strings.receiptRefused;
  }
}

final class ReceiptBook {
  ReceiptBook(this._store, this._log);

  final AudimusStore _store;
  final LogBuffer _log;
  final AsyncMutex _mutex = AsyncMutex();

  static String storeKey(String key) => '${Protocol.storageReceiptPrefix}$key';

  Future<List<Receipt>> load() => _mutex.run(_readAll);

  Future<Receipt?> find(String key) => _mutex.run(
    () async => _decode(storeKey(key), await _store.read(storeKey(key))),
  );

  Future<void> upsert(Receipt receipt) => _mutex.run(() async {
    await _store.write(storeKey(receipt.key), jsonEncode(receipt.toJson()));
    final keys = await _store.keysWithPrefix(Protocol.storageReceiptPrefix);
    if (keys.length > Protocol.storageReceiptsKeep) {
      final newestFirst = await _readAll();
      for (final extra in newestFirst.skip(Protocol.storageReceiptsKeep)) {
        await _store.delete(storeKey(extra.key));
      }
    }
  });

  Future<Receipt?> updateExisting(
    String key,
    Receipt Function(Receipt current) change,
  ) => _mutex.run(() async {
    final current = _decode(storeKey(key), await _store.read(storeKey(key)));
    if (current == null) {
      return null;
    }
    final next = change(current);
    await _store.write(storeKey(key), jsonEncode(next.toJson()));
    return next;
  });

  Future<void> remove(String key) =>
      _mutex.run(() => _store.delete(storeKey(key)));

  Future<List<Receipt>> _readAll() async {
    final receipts = <Receipt>[];
    for (final key in await _store.keysWithPrefix(
      Protocol.storageReceiptPrefix,
    )) {
      final receipt = _decode(key, await _store.read(key));
      if (receipt != null) {
        receipts.add(receipt);
      }
    }
    return receipts..sort(newestReceiptFirst);
  }

  Receipt? _decode(String storeKey, String? raw) {
    if (raw == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) {
        throw FormatException('Receipt is not an object.', raw);
      }
      return Receipt.fromJson(decoded);
    } on Object catch (error) {
      _log.add(
        'receipt $storeKey is unreadable and was ignored: '
        '${error.runtimeType}',
      );
      return null;
    }
  }
}
