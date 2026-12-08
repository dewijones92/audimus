import 'dart:async';
import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

Transport _transport(
  SendFunction send, {
  GzipEncoder? gzip,
  String endpoint = 'https://feedback.example.net',
  LogBuffer? log,
}) => Transport(
  endpoint: endpoint,
  send: send,
  log: log ?? LogBuffer(),
  gzip: gzip,
);

Future<SendOutcome> _post(Transport transport, {String body = '{}'}) =>
    transport.post(
      path: Protocol.pathsReports,
      body: body,
      idempotencyKey: 'ak_test',
    );

void main() {
  group('classifyResponse', () {
    test('an accepted reply without the duplicate flag is not a duplicate', () {
      final outcome = classifyResponse(202, '{"id":"r1"}');
      expect(outcome, isA<Accepted>());
      expect((outcome as Accepted).duplicate, isFalse);
    });

    test('a duplicate flag that is not exactly true is ignored', () {
      final outcome = classifyResponse(200, '{"id":"r1","duplicate":"yes"}');
      expect((outcome as Accepted).duplicate, isFalse);
    });

    test('a refusal needs a string reason', () {
      expect(classifyResponse(400, '{"refused":5}'), isA<NotYet>());
      expect(classifyResponse(400, '{"refused":"no"}'), isA<Refused>());
    });

    test('a refusal on a status below 400 is not final', () {
      expect(classifyResponse(302, '{"refused":"no"}'), isA<NotYet>());
    });

    test('a status below 200 is not recognised', () {
      expect(
        (classifyResponse(100, '') as NotYet).reason,
        NotYetReason.unrecognised,
      );
    });

    test('carries Retry-After on throttling and server errors only', () {
      expect(
        (classifyResponse(429, '', retryAfterSeconds: 60) as NotYet)
            .retryAfterSeconds,
        60,
      );
      expect(
        (classifyResponse(503, '', retryAfterSeconds: 60) as NotYet)
            .retryAfterSeconds,
        60,
      );
      expect(
        (classifyResponse(400, '', retryAfterSeconds: 60) as NotYet)
            .retryAfterSeconds,
        isNull,
      );
    });

    test(
      'every status in the never-final list is not final even with a refusal',
      () {
        for (final status in Protocol.refusalNeverFinalStatuses) {
          expect(
            classifyResponse(status, '{"refused":"no"}'),
            isA<NotYet>(),
            reason: '$status',
          );
        }
      },
    );
  });

  group('sendTimeout', () {
    test('never goes below the minimum or above the maximum', () {
      expect(sendTimeout(0).inSeconds, Protocol.timeoutMinSeconds);
      expect(sendTimeout(1 << 40).inSeconds, Protocol.timeoutMaxSeconds);
    });

    test('grows by a second for every started 4 KiB', () {
      final a = sendTimeout(200000).inSeconds;
      final b = sendTimeout(200000 + Protocol.timeoutBytesPerSecond).inSeconds;
      expect(b - a, 1);
    });
  });

  group('backoffFor', () {
    test('doubles each time up to the cap', () {
      expect(backoffFor(1).inSeconds, 30);
      expect(backoffFor(2).inSeconds, 60);
      expect(backoffFor(3).inSeconds, 120);
      expect(backoffFor(100).inSeconds, Protocol.retryBackoffMaxSeconds);
    });

    test('treats zero or fewer attempts as the first', () {
      expect(backoffFor(0).inSeconds, 30);
      expect(backoffFor(-4).inSeconds, 30);
    });
  });

  group('Transport.post', () {
    test('sends the body as UTF-8 to the endpoint plus the path', () async {
      TransportRequest? seen;
      await _post(
        _transport((request) async {
          seen = request;
          return const TransportResponse(status: 202, body: '{"id":"r1"}');
        }),
        body: '{"note":"café"}',
      );
      expect(utf8.decode(seen!.body), '{"note":"café"}');
      expect(seen!.url.toString(), 'https://feedback.example.net/v1/reports');
    });

    test(
      'copes with a trailing slash and a path prefix on the endpoint',
      () async {
        TransportRequest? seen;
        await _post(
          _transport((request) async {
            seen = request;
            return const TransportResponse(status: 202, body: '{"id":"r1"}');
          }, endpoint: 'https://example.net/feedback/'),
        );
        expect(seen!.url.toString(), 'https://example.net/feedback/v1/reports');
      },
    );

    test('compresses the body and says so when an encoder is given', () async {
      TransportRequest? seen;
      await _post(
        _transport((request) async {
          seen = request;
          return const TransportResponse(status: 202, body: '{"id":"r1"}');
        }, gzip: (bytes) => bytes.reversed.toList()),
        body: 'abc',
      );
      expect(seen!.body, utf8.encode('cba'));
      expect(
        seen!.headers[Protocol.headersContentEncoding],
        Protocol.encodingsGzip,
      );
    });

    test('an encoder that finishes later is waited for', () async {
      TransportRequest? seen;
      await _post(
        _transport((request) async {
          seen = request;
          return const TransportResponse(status: 202, body: '{"id":"r1"}');
        }, gzip: (bytes) async => bytes.reversed.toList()),
        body: 'abc',
      );
      expect(seen!.body, utf8.encode('cba'));
      expect(
        seen!.headers[Protocol.headersContentEncoding],
        Protocol.encodingsGzip,
      );
    });

    test('an encoder that fails sends the body plain and says so', () async {
      TransportRequest? seen;
      final log = LogBuffer();
      final outcome = await _post(
        _transport(
          (request) async {
            seen = request;
            return const TransportResponse(status: 202, body: '{"id":"r1"}');
          },
          gzip: (bytes) => throw StateError('no compression here'),
          log: log,
        ),
        body: 'abc',
      );
      expect(outcome, isA<Accepted>());
      expect(seen!.body, utf8.encode('abc'));
      expect(
        seen!.headers.containsKey(Protocol.headersContentEncoding),
        isFalse,
      );
      expect(log.lines().first, contains('compression failed'));
    });

    test('sizes the timeout from the bytes actually sent', () async {
      TransportRequest? seen;
      await _post(
        _transport((request) async {
          seen = request;
          return const TransportResponse(status: 202, body: '{"id":"r1"}');
        }),
        body: 'x' * 400000,
      );
      expect(seen!.timeout, sendTimeout(400000));
    });

    test('says no encoding header when it did not compress', () async {
      TransportRequest? seen;
      await _post(
        _transport((request) async {
          seen = request;
          return const TransportResponse(status: 202, body: '{"id":"r1"}');
        }),
      );
      expect(
        seen!.headers.containsKey(Protocol.headersContentEncoding),
        isFalse,
      );
    });

    test('an offline error is offline', () async {
      final outcome = await _post(
        _transport((request) async => throw const OfflineException()),
      );
      expect((outcome as NotYet).reason, NotYetReason.offline);
    });

    test('a timeout is no answer', () async {
      final outcome = await _post(
        _transport((request) async => throw TimeoutException('slow')),
      );
      expect((outcome as NotYet).reason, NotYetReason.noAnswer);
    });

    test('any other error is no answer and is logged by type', () async {
      final log = LogBuffer();
      final outcome = await _post(
        _transport((request) async => throw StateError('boom'), log: log),
      );
      expect((outcome as NotYet).reason, NotYetReason.noAnswer);
      expect(log.lines().single, contains('StateError'));
    });

    test(
      'an error thrown before a future is returned is still caught',
      () async {
        final outcome = await _post(
          _transport((request) => throw ArgumentError('early')),
        );
        expect((outcome as NotYet).reason, NotYetReason.noAnswer);
      },
    );

    test('reads Retry-After whatever its case and caps it', () async {
      final outcome = await _post(
        _transport(
          (request) async => const TransportResponse(
            status: 503,
            body: '',
            headers: {'retry-after': '999999'},
          ),
        ),
      );
      expect(
        (outcome as NotYet).retryAfterSeconds,
        Protocol.retryBackoffMaxSeconds,
      );
    });

    test('ignores a Retry-After that is not a number of seconds', () async {
      final outcome = await _post(
        _transport(
          (request) async => const TransportResponse(
            status: 503,
            body: '',
            headers: {'Retry-After': 'Wed, 21 Oct 2026 07:28:00 GMT'},
          ),
        ),
      );
      expect((outcome as NotYet).retryAfterSeconds, isNull);
    });

    test('logs what was sent and what came back without the body', () async {
      final log = LogBuffer();
      await _post(
        _transport(
          (request) async =>
              const TransportResponse(status: 202, body: '{"id":"r1"}'),
          log: log,
        ),
        body: '{"note":"private words"}',
      );
      final line = log.lines().single;
      expect(line, contains('ak_test'));
      expect(line, contains('status=202'));
      expect(line, isNot(contains('private words')));
    });
  });

  group('Transport.fetchStatus', () {
    test('reads a status reply', () async {
      Uri? seen;
      final result = await _transport((request) async {
        seen = request.url;
        return const TransportResponse(
          status: 200,
          body:
              '{"status":"live","issueUrl":"https://github.com/o/r/issues/5","issueNumber":5}',
        );
      }).fetchStatus('r 1');
      expect(seen!.path, '/v1/reports/r%201/status');
      final reply = (result as StatusFound).reply;
      expect(reply.status, ReceiptStatus.live);
      expect(reply.issueNumber, 5);
    });

    test('an unknown status word becomes unknown', () async {
      final result = await _transport(
        (request) async =>
            const TransportResponse(status: 200, body: '{"status":"flying"}'),
      ).fetchStatus('r1');
      expect((result as StatusFound).reply.status, ReceiptStatus.unknown);
    });

    test('a non-200 answer is unavailable', () async {
      final result = await _transport(
        (request) async => const TransportResponse(status: 404, body: ''),
      ).fetchStatus('r1');
      expect(result, isA<StatusUnavailable>());
    });

    test('says why a status could not be had', () async {
      Future<NotYetReason> reasonFor(int status) async {
        final result = await _transport(
          (request) async => TransportResponse(status: status, body: ''),
        ).fetchStatus('r1');
        return (result as StatusUnavailable).reason;
      }

      expect(await reasonFor(404), NotYetReason.notFound);
      expect(await reasonFor(503), NotYetReason.serverError);
      expect(await reasonFor(400), NotYetReason.unrecognised);
    });

    test('a page that is not JSON is unavailable', () async {
      final result = await _transport(
        (request) async => const TransportResponse(status: 200, body: '<html>'),
      ).fetchStatus('r1');
      expect(result, isA<StatusUnavailable>());
    });

    test('a reply with no status is unavailable and logged', () async {
      final log = LogBuffer();
      final result = await _transport(
        (request) async => const TransportResponse(status: 200, body: '{}'),
        log: log,
      ).fetchStatus('r1');
      expect(result, isA<StatusUnavailable>());
      expect(log.lines().single, contains('unreadable'));
    });

    test('being offline is reported as offline', () async {
      final result = await _transport(
        (request) async => throw const OfflineException(),
      ).fetchStatus('r1');
      expect((result as StatusUnavailable).reason, NotYetReason.offline);
    });
  });

  group('Transport.fetchStatusBatch', () {
    test('asks about every id in one canonical request', () async {
      TransportRequest? seen;
      final result = await _transport((request) async {
        seen = request;
        return const TransportResponse(
          status: 200,
          body:
              '{"statuses":[{"id":"r1","status":"live"},'
              '{"id":"r2","status":"closed"}]}',
        );
      }).fetchStatusBatch(['r1', 'r2']);
      expect(seen!.method, 'POST');
      expect(seen!.url.path, Protocol.pathsStatusBatch);
      expect(utf8.decode(seen!.body), '{"reports":[{"id":"r1"},{"id":"r2"}]}');
      expect(seen!.headers, {
        Protocol.headersContentType: Protocol.mediaTypesJson,
      });
      final reply = (result as BatchFound).reply;
      expect(reply.statuses.map((entry) => entry.id), ['r1', 'r2']);
      expect(reply.statuses.last.status, ReceiptStatus.closed);
    });

    test('says why a batch could not be had', () async {
      Future<NotYetReason> reasonFor(int status) async {
        final result = await _transport(
          (request) async => TransportResponse(status: status, body: ''),
        ).fetchStatusBatch(['r1']);
        return (result as BatchUnavailable).reason;
      }

      expect(await reasonFor(404), NotYetReason.notFound);
      expect(await reasonFor(502), NotYetReason.serverError);
      expect(await reasonFor(400), NotYetReason.unrecognised);
    });

    test('a reply that is not a batch is unavailable', () async {
      final result = await _transport(
        (request) async => const TransportResponse(status: 200, body: '{}'),
      ).fetchStatusBatch(['r1']);
      expect((result as BatchUnavailable).reason, NotYetReason.unrecognised);
    });

    test('being offline is reported as offline', () async {
      final result = await _transport(
        (request) async => throw const OfflineException(),
      ).fetchStatusBatch(['r1']);
      expect((result as BatchUnavailable).reason, NotYetReason.offline);
    });
  });
}
