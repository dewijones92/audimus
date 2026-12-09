import 'dart:convert';

import 'package:audimus/audimus.dart';

const String pendingCrashStorageKey = 'audimus.flutter.pendingCrash';

const int pendingCrashStackMaxLength = 20000;

class PendingCrashStore {
  PendingCrashStore(this._store);

  final AudimusStore _store;

  Future<CrashInfo?> read() async {
    final raw = await _store.read(pendingCrashStorageKey);
    if (raw == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?> && decoded['errorType'] is String) {
        final stack = decoded['stackTrace'];
        return CrashInfo(
          errorType: decoded['errorType']! as String,
          stackTrace: stack is String ? stack : null,
        );
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<void> write(CrashInfo crash) {
    final stack = crash.stackTrace;
    return _store.write(
      pendingCrashStorageKey,
      jsonEncode(<String, Object?>{
        'errorType': crash.errorType,
        if (stack != null)
          'stackTrace': String.fromCharCodes(
            stack.runes.take(pendingCrashStackMaxLength),
          ),
      }),
    );
  }

  Future<void> clear() => _store.delete(pendingCrashStorageKey);
}
