import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const ScreenshotPart testScreenshot = ScreenshotPart(
  name: 'screenshot-1.png',
  mimeType: 'image/png',
  base64: 'AAAA',
  width: 1,
  height: 1,
);

const String testEndpoint = 'https://feedback.example.test';
const String testApp = 'example-app';
const String testAppName = 'Example App';
const String testGithubRepo = 'example-org/example-app';

AudimusConfig testConfig({
  bool trustedDevice = false,
  String endpoint = testEndpoint,
}) => AudimusConfig(
  app: testApp,
  displayName: testAppName,
  appVersion: '1.2.3',
  build: '45',
  platform: ReportPlatform.android,
  endpoint: endpoint,
  githubRepo: testGithubRepo,
  installId: 'abcdef0123456789',
  trustedDevice: trustedDevice,
);

String withoutEmoji(String value) => splitLeadingEmoji(value).text;

String leadingEmoji(String value) => splitLeadingEmoji(value).emoji;

class FailableStore implements AudimusStore {
  FailableStore(this._inner);

  final AudimusStore _inner;
  bool failWrites = false;

  @override
  Future<String?> read(String key) => _inner.read(key);

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) {
      throw StateError('the disk is full');
    }
    await _inner.write(key, value);
  }

  @override
  Future<void> delete(String key) => _inner.delete(key);

  @override
  Future<List<String>> keysWithPrefix(String prefix) =>
      _inner.keysWithPrefix(prefix);
}

class AudimusTestWorld {
  AudimusTestWorld({
    bool trustedDevice = false,
    String endpoint = testEndpoint,
    bool withUrlOpener = true,
    this.withScreenshot = true,
    this.offline = false,
    this.receiptStatus = ReceiptStatus.live,
    AudimusOnlineProbe? looksOnline,
    AudimusOnlineListener? listenOnline,
    Duration pollInterval = const Duration(seconds: 60),
    AudimusDiagnosticsBuilder? diagnostics,
    AudimusRouteReader? routeOf,
    AudimusCrashChoiceListener? onCrashChoice,
    this.presentation = const AudimusPresentation(),
  }) {
    client = AudimusClient(
      config: testConfig(trustedDevice: trustedDevice, endpoint: endpoint),
      store: _failable,
      send: _send,
    );
    runtime = AudimusRuntime(
      client: client,
      pendingCrashes: pending,
      diagnostics:
          diagnostics ??
          (crash, route) async => buildAudimusDiagnostics(
            app: testApp,
            appVersion: '1.2.3',
            platform: 'android',
            log: client.log,
            route: route,
            crashStack: crash?.stackTrace,
          ),
      openUrl: withUrlOpener ? (url) async => opened.add(url) : null,
      routeOf: routeOf ?? (_) => '/home',
      onCrashChoice: onCrashChoice,
      captureScreenshot: (_) async => withScreenshot ? testScreenshot : null,
      looksOnline: looksOnline ?? (_) async => true,
      listenOnline: listenOnline ?? (_) => () {},
      pollInterval: pollInterval,
    );
  }

  final MemoryStore store = MemoryStore();
  final MemoryStore pendingStore = MemoryStore();
  late final PendingCrashStore pending = PendingCrashStore(pendingStore);
  late final FailableStore _failable = FailableStore(store);
  final List<TransportRequest> requests = <TransportRequest>[];
  final List<Uri> opened = <Uri>[];
  final bool withScreenshot;
  final AudimusPresentation presentation;
  bool offline;
  bool refuseReports = false;
  ReceiptStatus receiptStatus;

  late final AudimusClient client;
  late final AudimusRuntime runtime;
  int _next = 0;

  bool get failSaves => _failable.failWrites;

  set failSaves(bool value) => _failable.failWrites = value;

  Future<TransportResponse> _send(TransportRequest request) async {
    if (offline) {
      throw const OfflineException();
    }
    requests.add(request);
    if (request.method == 'GET') {
      return TransportResponse(status: 200, body: jsonEncode(_statusEntry()));
    }
    if (request.url.path == Protocol.pathsStatusBatch) {
      final asked =
          jsonDecode(utf8.decode(request.body)) as Map<String, Object?>;
      final ids = [
        for (final query in asked['reports']! as List<Object?>)
          (query! as Map<String, Object?>)['id']! as String,
      ];
      return TransportResponse(
        status: 200,
        body: jsonEncode({
          'statuses': [
            for (final id in ids) {'id': id, ..._statusEntry()},
          ],
        }),
      );
    }
    if (refuseReports) {
      return TransportResponse(
        status: 422,
        body: jsonEncode({
          Protocol.refusalField: 'That is not something we take',
        }),
      );
    }
    return TransportResponse(
      status: 201,
      body: jsonEncode({'id': 'r${_next++}', 'status': 'queued'}),
    );
  }

  Map<String, Object?> _statusEntry() => {
    'status': receiptStatus.wire,
    if (receiptStatus == ReceiptStatus.live)
      'issueUrl': 'https://example.test/issues/7',
  };

  List<TransportRequest> get statusRequests => [
    for (final request in requests)
      if (request.url.path == Protocol.pathsStatusBatch ||
          request.method == 'GET')
        request,
  ];

  List<Map<String, Object?>> bodies(String path) => [
    for (final request in requests)
      if (request.method == 'POST' && request.url.path == path)
        jsonDecode(utf8.decode(request.body)) as Map<String, Object?>,
  ];

  List<Map<String, Object?>> get reports => bodies(Protocol.pathsReports);

  List<Map<String, Object?>> get attachments =>
      bodies(Protocol.pathsAttachments);

  Future<void> save(String note) async {
    final state = (await client.openSheet()).withNote(note);
    await runtime.submit(state);
  }

  Widget host({
    required Widget Function(BuildContext context) home,
    GlobalKey<NavigatorState>? navigatorKey,
    TransitionBuilder? builder,
  }) => AudimusScope(
    runtime: runtime,
    presentation: presentation,
    child: MaterialApp(
      navigatorKey: navigatorKey,
      builder: builder,
      home: Scaffold(body: Builder(builder: home)),
    ),
  );
}

void useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
