@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

class _Seen {
  _Seen(this.method, this.path, this.headers, this.body);

  final String method;
  final String path;
  final Map<String, String> headers;
  final List<int> body;
}

Future<(HttpServer, List<_Seen>)> _serve(
  Future<void> Function(HttpRequest request, List<int> body) respond,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final seen = <_Seen>[];
  server.listen((request) async {
    final body = await request.fold<List<int>>(
      <int>[],
      (all, chunk) => all..addAll(chunk),
    );
    seen.add(
      _Seen(request.method, request.uri.path, {
        for (final name in ['content-type', 'x-test', 'content-length'])
          if (request.headers.value(name) != null)
            name: request.headers.value(name)!,
      }, body),
    );
    await respond(request, body);
  });
  addTearDown(() => server.close(force: true));
  return (server, seen);
}

TransportRequest _request(
  HttpServer server, {
  String method = 'POST',
  List<int> body = const <int>[],
  Duration timeout = const Duration(seconds: 5),
}) => TransportRequest(
  method: method,
  url: Uri.parse('http://127.0.0.1:${server.port}/v1/reports'),
  headers: const {'content-type': 'application/json', 'x-test': 'yes'},
  body: body,
  timeout: timeout,
);

void main() {
  test('posts the body and headers and returns status and text', () async {
    final (server, seen) = await _serve((request, body) async {
      request.response
        ..statusCode = 201
        ..headers.set('retry-after', '7')
        ..write('{"id":"r1"}');
      await request.response.close();
    });

    final response = await sendAudimusRequest(
      _request(server, body: utf8.encode('{"a":1}')),
    );

    expect(response.status, 201);
    expect(response.body, '{"id":"r1"}');
    expect(response.headers['retry-after'], '7');
    expect(seen.single.method, 'POST');
    expect(seen.single.path, '/v1/reports');
    expect(seen.single.headers['x-test'], 'yes');
    expect(utf8.decode(seen.single.body), '{"a":1}');
  });

  test('a GET sends no body', () async {
    final (server, seen) = await _serve((request, body) async {
      request.response.write('ok');
      await request.response.close();
    });

    final response = await sendAudimusRequest(_request(server, method: 'GET'));

    expect(response.status, 200);
    expect(seen.single.body, isEmpty);
  });

  test('a refusal status is returned, not thrown', () async {
    final (server, _) = await _serve((request, body) async {
      request.response
        ..statusCode = 422
        ..write('{"refused":"No"}');
      await request.response.close();
    });

    final response = await sendAudimusRequest(_request(server));

    expect(response.status, 422);
    expect(response.body, contains('refused'));
  });

  test('a redirected POST is returned, not sent on to another path', () async {
    final (server, seen) = await _serve((request, body) async {
      if (request.uri.path == '/v1/reports') {
        request.response
          ..statusCode = 303
          ..headers.set('location', '/elsewhere');
      }
      await request.response.close();
    });

    final response = await sendAudimusRequest(
      _request(server, body: utf8.encode('{"a":1}')),
    );

    expect(response.status, 303);
    expect(seen.map((request) => request.path), ['/v1/reports']);
  });

  test('a redirected GET is returned, not followed', () async {
    final (server, seen) = await _serve((request, body) async {
      if (request.uri.path == '/v1/reports') {
        request.response
          ..statusCode = 307
          ..headers.set('location', '/elsewhere');
      }
      await request.response.close();
    });

    final response = await sendAudimusRequest(_request(server, method: 'GET'));

    expect(response.status, 307);
    expect(seen.map((request) => request.path), ['/v1/reports']);
  });

  test('a connection that cannot be made reads as offline', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final request = _request(server);
    await server.close(force: true);

    await expectLater(
      sendAudimusRequest(request),
      throwsA(isA<OfflineException>()),
    );
  });

  test('a server that never answers hits the request timeout', () async {
    final (server, _) = await _serve((request, body) async {});

    await expectLater(
      sendAudimusRequest(
        _request(server, timeout: const Duration(milliseconds: 200)),
      ),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('audimusGzip round-trips through the standard decoder', () async {
    final packed = await audimusGzip(utf8.encode('feedback'));
    expect(utf8.decode(gzip.decode(packed)), 'feedback');
  });

  test('audimusLooksOnline is true for a host that resolves', () async {
    expect(await audimusLooksOnline(Uri.parse('http://localhost')), isTrue);
  });

  test('audimusLooksOnline is false for a host that does not', () async {
    expect(
      await audimusLooksOnline(Uri.parse('https://nothing.invalid')),
      isFalse,
    );
  });

  test('listenForAudimusOnline returns a stop function that is safe', () {
    final stop = listenForAudimusOnline(() {});
    stop();
    stop();
  });
}
