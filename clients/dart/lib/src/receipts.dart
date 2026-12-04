import 'dart:convert';

import 'generated/models.g.dart';
import 'generated/protocol.g.dart';
import 'generated/strings.g.dart';
import 'log_buffer.dart';
import 'mutex.dart';
import 'store.dart';
import 'support_link.dart';
import 'text.dart';

enum ReceiptState { waiting, checking, live, shipped, refused }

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

  bool get isOpen =>
      state == ReceiptState.checking || state == ReceiptState.live;

  Receipt withState(ReceiptState next) => Receipt(
    key: key,
    state: next,
    createdAtMs: createdAtMs,
    reportId: reportId,
    title: title,
    issueUrl: issueUrl,
    issueNumber: issueNumber,
    shippedIn: shippedIn,
  );

  Receipt withStatus(StatusReply reply) => Receipt(
    key: key,
    state: switch (reply.status) {
      ReceiptStatus.queued ||
      ReceiptStatus.held ||
      ReceiptStatus.unknown => ReceiptState.checking,
      ReceiptStatus.live => ReceiptState.live,
      ReceiptStatus.shipped => ReceiptState.shipped,
    },
    createdAtMs: createdAtMs,
    reportId: reportId,
    title: title,
    issueUrl: _usableIssueUrl(reply.issueUrl) ?? issueUrl,
    issueNumber: reply.issueNumber ?? issueNumber,
    shippedIn: reply.shippedIn ?? shippedIn,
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
    case ReceiptState.refused:
      return strings.receiptRefused;
  }
}

final class ReceiptBook {
  ReceiptBook(this._store, this._log);

  final AudimusStore _store;
  final LogBuffer _log;
  final AsyncMutex _mutex = AsyncMutex();

  Future<List<Receipt>> load() => _mutex.run(_read);

  Future<Receipt?> find(String key) async {
    for (final receipt in await load()) {
      if (receipt.key == key) {
        return receipt;
      }
    }
    return null;
  }

  Future<void> upsert(Receipt receipt) => _mutex.run(() async {
    final kept = [
      for (final existing in await _read())
        if (existing.key != receipt.key) existing,
      receipt,
    ]..sort(newestReceiptFirst);
    final trimmed = kept.take(Protocol.storageReceiptsKeep).toList();
    await _store.write(
      Protocol.storageReceipts,
      jsonEncode([for (final entry in trimmed) entry.toJson()]),
    );
  });

  Future<List<Receipt>> _read() async {
    final raw = await _store.read(Protocol.storageReceipts);
    if (raw == null) {
      return <Receipt>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) {
        throw FormatException('Receipts are not a list.', raw);
      }
      return [
        for (final item in decoded)
          if (item is Map<String, Object?>) Receipt.fromJson(item),
      ];
    } on Object catch (error) {
      _log.add(
        'receipts are unreadable and were ignored: ${error.runtimeType}',
      );
      return <Receipt>[];
    }
  }
}
