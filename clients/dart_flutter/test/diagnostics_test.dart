import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/diagnostics.dart'
    show audimusDiagnosticsSchema;
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _build({
  LogBuffer? log,
  Map<String, Object?> extras = const <String, Object?>{},
  String? route,
  String? crashStack,
}) => buildAudimusDiagnostics(
  app: 'example-app',
  appVersion: '1.2.3',
  platform: 'android',
  log: log ?? LogBuffer(),
  extras: extras,
  route: route,
  crashStack: crashStack,
);

void main() {
  test('carries the schema, the app identity and the log', () {
    final log = LogBuffer()..add('something happened');
    final diagnostics = _build(log: log);

    expect(diagnostics['schema'], audimusDiagnosticsSchema);
    expect(diagnostics['app'], 'example-app');
    expect(diagnostics['appVersion'], '1.2.3');
    expect(diagnostics['platform'], 'android');
    expect(diagnostics['log'], log.lines());
  });

  test('leaves out what it was not given', () {
    final diagnostics = _build();

    expect(
      diagnostics.keys,
      unorderedEquals(['schema', 'app', 'appVersion', 'platform', 'log']),
    );
  });

  test('includes the optional fields when given', () {
    final diagnostics = buildAudimusDiagnostics(
      app: 'example-app',
      appVersion: '1.2.3',
      platform: 'android',
      log: LogBuffer(),
      build: '45',
      osVersion: '14',
      device: 'Example Phone',
      route: '/home',
      screenSize: '1080x2400',
      pixelRatio: '2.75',
      crashStack: '#0 a (a.dart:1)',
    );

    expect(diagnostics['build'], '45');
    expect(diagnostics['osVersion'], '14');
    expect(diagnostics['device'], 'Example Phone');
    expect(diagnostics['route'], '/home');
    expect(diagnostics['screenSize'], '1080x2400');
    expect(diagnostics['pixelRatio'], '2.75');
    expect(diagnostics['crashStack'], '#0 a (a.dart:1)');
  });

  test('extras are added', () {
    final diagnostics = _build(extras: {'theme': 'dark', 'courses': 3});

    expect(diagnostics['theme'], 'dark');
    expect(diagnostics['courses'], 3);
  });

  test('extras can never overwrite the standard keys', () {
    final diagnostics = _build(
      route: '/real',
      extras: {
        'schema': 99,
        'app': 'other',
        'appVersion': '0',
        'platform': 'ios',
        'route': '/spoofed',
        'log': ['spoofed'],
      },
    );

    expect(diagnostics['schema'], audimusDiagnosticsSchema);
    expect(diagnostics['app'], 'example-app');
    expect(diagnostics['appVersion'], '1.2.3');
    expect(diagnostics['platform'], 'android');
    expect(diagnostics['route'], '/real');
    expect(diagnostics['log'], isNot(['spoofed']));
  });
}
