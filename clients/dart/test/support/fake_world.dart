import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audimus/audimus.dart';

final Directory _contractRoot = Directory('../../contract');

Object? readContractJson(String relativePath) =>
    jsonDecode(File('${_contractRoot.path}/$relativePath').readAsStringSync());

List<File> contractFiles(String relativeDirectory) =>
    Directory('${_contractRoot.path}/$relativeDirectory')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

final class FakeClock {
  FakeClock([DateTime? start]) : now = start ?? DateTime.utc(2026, 12, 4, 10);

  DateTime now;

  DateTime call() => now;

  void advance(Duration by) {
    now = now.add(by);
  }
}

final class RecordedRequest {
  const RecordedRequest({
    required this.method,
    required this.path,
    required this.key,
    required this.body,
    required this.headers,
  });

  final String method;
  final String path;
  final String? key;
  final String body;
  final Map<String, String> headers;
}

final class FakeServer {
  final Map<String, String> reports = <String, String>{};
  final Map<String, String> attachments = <String, String>{};
  final List<RecordedRequest> requests = <RecordedRequest>[];
  final Map<String, TransportResponse> statusReplies =
      <String, TransportResponse>{};
  final List<Map<String, Object?>> _script = <Map<String, Object?>>[];
  bool online = true;
  void Function(RecordedRequest request)? onRequest;

  void setScript(List<Object?> items) {
    _script.clear();
    for (final raw in items) {
      final item = (raw! as Map<String, Object?>);
      final times = (item['times'] as int?) ?? 1;
      for (var index = 0; index < times; index++) {
        _script.add(item);
      }
    }
  }

  Future<TransportResponse> handle(TransportRequest request) async {
    if (!online) {
      throw const OfflineException();
    }
    final recorded = RecordedRequest(
      method: request.method,
      path: request.url.path,
      key: request.headers[Protocol.headersIdempotencyKey],
      body: utf8.decode(request.body),
      headers: request.headers,
    );
    requests.add(recorded);
    onRequest?.call(recorded);

    if (_script.isNotEmpty) {
      final item = _script.removeAt(0);
      if (item['acceptButLoseReply'] == true) {
        _store(recorded);
        throw TimeoutException('The reply was lost.');
      }
      final failure = item['throw'];
      if (failure == 'offline') {
        throw const OfflineException();
      }
      if (failure == 'timeout') {
        throw TimeoutException('No answer.');
      }
      final respond = item['respond'] as Map<String, Object?>?;
      if (respond != null) {
        return TransportResponse(
          status: respond['status']! as int,
          body: (respond['body'] as String?) ?? '',
          headers: {
            for (final entry
                in ((respond['headers'] as Map<String, Object?>?) ??
                        <String, Object?>{})
                    .entries)
              entry.key: entry.value! as String,
          },
        );
      }
    }

    if (recorded.method == 'GET') {
      final id = Uri.decodeComponent(recorded.path.split('/')[3]);
      return statusReplies[id] ??
          const TransportResponse(status: 200, body: '{"status":"queued"}');
    }
    final duplicate = _store(recorded);
    return TransportResponse(
      status: 202,
      body: jsonEncode({'id': 'r-${recorded.key}', 'duplicate': duplicate}),
    );
  }

  bool _store(RecordedRequest request) {
    final key = request.key!;
    final target = request.path.endsWith('attachments') ? attachments : reports;
    final duplicate = target.containsKey(key);
    target[key] = request.body;
    return duplicate;
  }
}

AudimusConfig testConfig({bool trustedDevice = false}) => AudimusConfig(
  app: 'example-app',
  appVersion: '1.2.3',
  platform: ReportPlatform.android,
  endpoint: 'https://feedback.example.net',
  githubRepo: 'example-org/example-app',
  build: '12',
  osVersion: 'Android 15',
  installId: 'inst_test',
  trustedDevice: trustedDevice,
);

AudimusClient testClient({
  required MemoryStore store,
  required FakeServer server,
  required FakeClock clock,
  AudimusConfig? config,
  GzipEncoder? gzip,
  Random? random,
}) => AudimusClient(
  config: config ?? testConfig(),
  store: store,
  send: server.handle,
  clock: clock.call,
  random: random ?? Random(7),
  gzip: gzip,
);

ScreenshotPart testScreenshot(int number) => ScreenshotPart(
  name: 'screen-$number.jpg',
  mimeType: 'image/jpeg',
  base64: 'AAAA',
  width: 10,
  height: 20,
);
