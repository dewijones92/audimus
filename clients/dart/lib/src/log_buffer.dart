import 'clock.dart';
import 'generated/protocol.g.dart';
import 'text.dart';

final class LogRecord {
  LogRecord({
    required this.message,
    required this.firstAtMs,
    required this.lastAtMs,
    this.count = 1,
  });

  final String message;
  final int firstAtMs;
  int lastAtMs;
  int count;

  String format() {
    final stamp = formatUtcSeconds(
      DateTime.fromMillisecondsSinceEpoch(lastAtMs, isUtc: true),
    );
    final repeat = count > 1 ? ' (×$count)' : '';
    return '$stamp $message$repeat';
  }
}

final class LogBuffer {
  LogBuffer([Clock? clock]) : _clock = clock ?? systemClock;

  final Clock _clock;
  final List<LogRecord> _records = <LogRecord>[];

  int get length => _records.length;

  void add(String message) {
    final now = _clock().millisecondsSinceEpoch;
    final line = _fit(message);
    final from =
        _records.length > Protocol.logMergeWindow
            ? _records.length - Protocol.logMergeWindow
            : 0;
    for (var index = _records.length - 1; index >= from; index--) {
      final record = _records[index];
      if (record.message == line) {
        record.count++;
        record.lastAtMs = now;
        return;
      }
    }
    _records.add(LogRecord(message: line, firstAtMs: now, lastAtMs: now));
    if (_records.length > Protocol.logCapacity) {
      _records.removeRange(0, _records.length - Protocol.logCapacity);
    }
  }

  List<String> lines() => [for (final record in _records) record.format()];

  String _fit(String message) {
    final flat = message.replaceAll(RegExp(r'\s+'), ' ');
    if (codePointCount(flat) <= Protocol.logMaxLineLength) {
      return flat;
    }
    const room = Protocol.logMaxLineLength - 1;
    return '${takeCodePoints(flat, room)}…';
  }
}
