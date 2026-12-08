import 'dart:async';
import 'dart:convert';

import 'canonical_json.dart';
import 'generated/models.g.dart';
import 'generated/protocol.g.dart';
import 'log_buffer.dart';

final class TransportRequest {
  const TransportRequest({
    required this.method,
    required this.url,
    required this.headers,
    required this.body,
    required this.timeout,
  });

  final String method;
  final Uri url;
  final Map<String, String> headers;
  final List<int> body;
  final Duration timeout;
}

final class TransportResponse {
  const TransportResponse({
    required this.status,
    required this.body,
    this.headers = const <String, String>{},
  });

  final int status;
  final String body;
  final Map<String, String> headers;
}

typedef SendFunction =
    Future<TransportResponse> Function(TransportRequest request);

typedef GzipEncoder = FutureOr<List<int>> Function(List<int> bytes);

final class OfflineException implements Exception {
  const OfflineException([this.message = 'The device is offline.']);

  final String message;

  @override
  String toString() => 'OfflineException: $message';
}

enum NotYetReason {
  offline,
  noAnswer,
  serverError,
  notFound,
  redirect,
  rateLimited,
  unrecognised,
}

sealed class SendOutcome {
  const SendOutcome();
}

final class Accepted extends SendOutcome {
  const Accepted({required this.reportId, required this.duplicate});

  final String reportId;
  final bool duplicate;
}

final class Refused extends SendOutcome {
  const Refused({required this.status, required this.reason});

  final int status;
  final String reason;
}

final class NotYet extends SendOutcome {
  const NotYet(this.reason, {this.status, this.retryAfterSeconds});

  final NotYetReason reason;
  final int? status;
  final int? retryAfterSeconds;
}

sealed class StatusResult {
  const StatusResult();
}

final class StatusFound extends StatusResult {
  const StatusFound(this.reply);

  final StatusReply reply;
}

final class StatusUnavailable extends StatusResult {
  const StatusUnavailable(this.reason);

  final NotYetReason reason;
}

sealed class BatchResult {
  const BatchResult();
}

final class BatchFound extends BatchResult {
  const BatchFound(this.reply);

  final StatusBatchReply reply;
}

final class BatchUnavailable extends BatchResult {
  const BatchUnavailable(this.reason);

  final NotYetReason reason;
}

NotYetReason _statusFailureReason(int status) {
  if (status == 404) {
    return NotYetReason.notFound;
  }
  if (status >= 500) {
    return NotYetReason.serverError;
  }
  return NotYetReason.unrecognised;
}

Duration sendTimeout(int bytes) {
  final seconds =
      Protocol.timeoutBaseSeconds +
      (bytes + Protocol.timeoutBytesPerSecond - 1) ~/
          Protocol.timeoutBytesPerSecond;
  return Duration(
    seconds: seconds.clamp(
      Protocol.timeoutMinSeconds,
      Protocol.timeoutMaxSeconds,
    ),
  );
}

Duration backoffFor(int attempts) {
  final exponent = (attempts - 1).clamp(0, 20);
  final seconds = Protocol.retryBackoffBaseSeconds * (1 << exponent);
  return Duration(
    seconds:
        seconds > Protocol.retryBackoffMaxSeconds
            ? Protocol.retryBackoffMaxSeconds
            : seconds,
  );
}

Map<String, Object?>? _jsonObject(String body) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    return null;
  }
  return decoded is Map<String, Object?> ? decoded : null;
}

SendOutcome classifyResponse(
  int status,
  String body, {
  int? retryAfterSeconds,
}) {
  final parsed = _jsonObject(body);
  if (status >= 200 && status < 300) {
    final identifier = parsed?[Protocol.acceptedIdField];
    if (identifier is String && identifier.isNotEmpty) {
      return Accepted(
        reportId: identifier,
        duplicate: parsed?[Protocol.acceptedDuplicateField] == true,
      );
    }
    return NotYet(NotYetReason.unrecognised, status: status);
  }
  if (status >= 300 && status < 400) {
    return NotYet(NotYetReason.redirect, status: status);
  }
  if (status >= 500) {
    return NotYet(
      NotYetReason.serverError,
      status: status,
      retryAfterSeconds: retryAfterSeconds,
    );
  }
  if (Protocol.refusalNeverFinalStatuses.contains(status)) {
    return NotYet(
      status == 404 ? NotYetReason.notFound : NotYetReason.rateLimited,
      status: status,
      retryAfterSeconds: retryAfterSeconds,
    );
  }
  if (status >= 400 && status < 500) {
    final reason = parsed?[Protocol.refusalField];
    if (reason is String) {
      return Refused(status: status, reason: reason);
    }
  }
  return NotYet(NotYetReason.unrecognised, status: status);
}

int? _retryAfterSeconds(TransportResponse response) {
  final wanted = Protocol.headersRetryAfter.toLowerCase();
  for (final entry in response.headers.entries) {
    if (entry.key.toLowerCase() == wanted) {
      final seconds = int.tryParse(entry.value.trim());
      if (seconds == null || seconds < 0) {
        return null;
      }
      return seconds > Protocol.retryBackoffMaxSeconds
          ? Protocol.retryBackoffMaxSeconds
          : seconds;
    }
  }
  return null;
}

final class Transport {
  Transport({
    required String endpoint,
    required SendFunction send,
    required LogBuffer log,
    GzipEncoder? gzip,
  }) : _endpoint =
           endpoint.endsWith('/')
               ? endpoint.substring(0, endpoint.length - 1)
               : endpoint,
       _send = send,
       _log = log,
       _gzip = gzip;

  final String _endpoint;
  final SendFunction _send;
  final LogBuffer _log;
  final GzipEncoder? _gzip;

  Future<SendOutcome> post({
    required String path,
    required String body,
    required String idempotencyKey,
  }) async {
    final plain = utf8.encode(body);
    final encoder = _gzip;
    List<int> bytes = plain;
    var compressed = false;
    if (encoder != null) {
      try {
        bytes = await encoder(plain);
        compressed = true;
      } on Object catch (error) {
        _log.add(
          'POST $path key=$idempotencyKey -> compression failed '
          '(${error.runtimeType}), sending uncompressed',
        );
      }
    }
    final headers = <String, String>{
      Protocol.headersContentType: Protocol.mediaTypesJson,
      Protocol.headersIdempotencyKey: idempotencyKey,
      if (compressed) Protocol.headersContentEncoding: Protocol.encodingsGzip,
    };
    final request = TransportRequest(
      method: 'POST',
      url: Uri.parse('$_endpoint$path'),
      headers: headers,
      body: bytes,
      timeout: sendTimeout(bytes.length),
    );
    try {
      final response = await _send(request).timeout(request.timeout);
      final outcome = classifyResponse(
        response.status,
        response.body,
        retryAfterSeconds: _retryAfterSeconds(response),
      );
      _log.add(
        'POST $path key=$idempotencyKey bytes=${bytes.length} '
        'status=${response.status} -> ${_describe(outcome)}',
      );
      return outcome;
    } on OfflineException {
      _log.add('POST $path key=$idempotencyKey -> offline');
      return const NotYet(NotYetReason.offline);
    } on TimeoutException {
      _log.add(
        'POST $path key=$idempotencyKey -> no answer within '
        '${request.timeout.inSeconds}s',
      );
      return const NotYet(NotYetReason.noAnswer);
    } on Object catch (error) {
      _log.add(
        'POST $path key=$idempotencyKey -> ${error.runtimeType} '
        'while sending',
      );
      return const NotYet(NotYetReason.noAnswer);
    }
  }

  Future<StatusResult> fetchStatus(String reportId) async {
    final path = Protocol.pathsReportStatus.replaceFirst(
      '{id}',
      Uri.encodeComponent(reportId),
    );
    final request = TransportRequest(
      method: 'GET',
      url: Uri.parse('$_endpoint$path'),
      headers: const <String, String>{},
      body: const <int>[],
      timeout: sendTimeout(0),
    );
    try {
      final response = await _send(request).timeout(request.timeout);
      if (response.status == 200) {
        final parsed = _jsonObject(response.body);
        if (parsed != null) {
          return StatusFound(StatusReply.fromJson(parsed));
        }
      }
      _log.add('GET $path status=${response.status} -> unavailable');
      return StatusUnavailable(_statusFailureReason(response.status));
    } on OfflineException {
      return const StatusUnavailable(NotYetReason.offline);
    } on FormatException catch (error) {
      _log.add('GET $path -> unreadable status reply: ${error.message}');
      return const StatusUnavailable(NotYetReason.unrecognised);
    } on Object catch (error) {
      _log.add('GET $path -> ${error.runtimeType} while checking');
      return const StatusUnavailable(NotYetReason.noAnswer);
    }
  }

  Future<BatchResult> fetchStatusBatch(List<String> reportIds) async {
    const path = Protocol.pathsStatusBatch;
    final body = utf8.encode(
      canonicalJson(
        StatusBatchRequest(
          reports: [for (final id in reportIds) StatusBatchQuery(id: id)],
        ).toJson(),
      ),
    );
    final request = TransportRequest(
      method: 'POST',
      url: Uri.parse('$_endpoint$path'),
      headers: const <String, String>{
        Protocol.headersContentType: Protocol.mediaTypesJson,
      },
      body: body,
      timeout: sendTimeout(body.length),
    );
    try {
      final response = await _send(request).timeout(request.timeout);
      if (response.status == 200) {
        final parsed = _jsonObject(response.body);
        if (parsed != null) {
          final reply = StatusBatchReply.fromJson(parsed);
          _log.add(
            'POST $path asked=${reportIds.length} '
            'answered=${reply.statuses.length}',
          );
          return BatchFound(reply);
        }
      }
      _log.add('POST $path status=${response.status} -> unavailable');
      return BatchUnavailable(_statusFailureReason(response.status));
    } on OfflineException {
      return const BatchUnavailable(NotYetReason.offline);
    } on FormatException catch (error) {
      _log.add('POST $path -> unreadable status reply: ${error.message}');
      return const BatchUnavailable(NotYetReason.unrecognised);
    } on Object catch (error) {
      _log.add('POST $path -> ${error.runtimeType} while checking');
      return const BatchUnavailable(NotYetReason.noAnswer);
    }
  }

  String _describe(SendOutcome outcome) => switch (outcome) {
    Accepted(:final reportId, :final duplicate) =>
      'accepted id=$reportId duplicate=$duplicate',
    Refused(:final reason) => 'refused "$reason"',
    NotYet(:final reason) => 'not yet (${reason.name})',
  };
}
