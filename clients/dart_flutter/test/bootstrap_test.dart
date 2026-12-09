import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/diagnostics.dart'
    show audimusDiagnosticsSchema;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_world.dart';

Future<TransportResponse> _offline(TransportRequest request) async =>
    throw const OfflineException();

AudimusSetup _setup({
  String endpoint = testEndpoint,
  AudimusStore? store,
  FutureOr<Map<String, Object?>> Function()? extras,
  AudimusDirectoryResolver? directory,
}) => AudimusSetup(
  endpoint: endpoint,
  app: testApp,
  appVersion: '1.2.3',
  githubRepo: testGithubRepo,
  displayName: testAppName,
  build: '45',
  osVersion: '14',
  device: 'Example Phone',
  store: store,
  send: _offline,
  diagnosticsExtras: extras,
  nativeDirectory: directory,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('audimusPlatform', () {
    test('web wins over the target platform', () {
      for (final target in TargetPlatform.values) {
        expect(
          audimusPlatform(isWeb: true, target: target),
          ReportPlatform.web,
        );
      }
    });

    test('maps each native target', () {
      expect(
        audimusPlatform(isWeb: false, target: TargetPlatform.android),
        ReportPlatform.android,
      );
      expect(
        audimusPlatform(isWeb: false, target: TargetPlatform.iOS),
        ReportPlatform.ios,
      );
      for (final desktop in [
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ]) {
        expect(
          audimusPlatform(isWeb: false, target: desktop),
          ReportPlatform.desktop,
        );
      }
      expect(
        audimusPlatform(isWeb: false, target: TargetPlatform.fuchsia),
        ReportPlatform.other,
      );
    });
  });

  group('createAudimusRuntime', () {
    test('an empty endpoint gives no runtime', () async {
      expect(await createAudimusRuntime(_setup(endpoint: '')), isNull);
    });

    test('builds a client from the setup', () async {
      final runtime =
          (await createAudimusRuntime(_setup(store: MemoryStore())))!;
      final config = runtime.client.config;

      expect(config.app, testApp);
      expect(config.appVersion, '1.2.3');
      expect(config.build, '45');
      expect(config.osVersion, '14');
      expect(config.endpoint, testEndpoint);
      expect(config.githubRepo, testGithubRepo);
      expect(config.appName, testAppName);
      expect(config.platform, ReportPlatform.android);
      expect(config.trustedDevice, isFalse);
      runtime.dispose();
    });

    test('an explicit platform overrides the detected one', () async {
      final runtime =
          (await createAudimusRuntime(
            AudimusSetup(
              endpoint: testEndpoint,
              app: testApp,
              appVersion: '1',
              githubRepo: testGithubRepo,
              platform: ReportPlatform.desktop,
              store: MemoryStore(),
              send: _offline,
            ),
          ))!;

      expect(runtime.client.config.platform, ReportPlatform.desktop);
      runtime.dispose();
    });

    test('the install id is made once and kept in the store', () async {
      final store = MemoryStore();

      final first = (await createAudimusRuntime(_setup(store: store)))!;
      final second = (await createAudimusRuntime(_setup(store: store)))!;

      expect(first.client.config.installId, isNotEmpty);
      expect(second.client.config.installId, first.client.config.installId);
      first.dispose();
      second.dispose();
    });

    test('the given log buffer is the one the client uses', () async {
      final log = LogBuffer();
      final runtime =
          (await createAudimusRuntime(_setup(store: MemoryStore()), log: log))!;

      expect(runtime.client.log, same(log));
      runtime.dispose();
    });

    test(
      'diagnostics carry the identity, the crash stack and extras',
      () async {
        final runtime =
            (await createAudimusRuntime(
              _setup(
                store: MemoryStore(),
                extras: () async => {'theme': 'dark'},
              ),
            ))!;

        final diagnostics = await runtime.diagnostics(
          const CrashInfo(errorType: 'E', stackTrace: '#0 a (a.dart:1)'),
          '/home',
        );

        expect(diagnostics['app'], testApp);
        expect(diagnostics['appVersion'], '1.2.3');
        expect(diagnostics['platform'], 'android');
        expect(diagnostics['build'], '45');
        expect(diagnostics['osVersion'], '14');
        expect(diagnostics['device'], 'Example Phone');
        expect(diagnostics['route'], '/home');
        expect(diagnostics['crashStack'], '#0 a (a.dart:1)');
        expect(diagnostics['theme'], 'dark');
        expect(diagnostics['schema'], audimusDiagnosticsSchema);
        runtime.dispose();
      },
    );

    test('a trusted device is carried into the config', () async {
      final runtime =
          (await createAudimusRuntime(
            AudimusSetup(
              endpoint: testEndpoint,
              app: testApp,
              appVersion: '1',
              githubRepo: testGithubRepo,
              trustedDevice: true,
              store: MemoryStore(),
              send: _offline,
            ),
          ))!;

      expect(runtime.client.config.trustedDevice, isTrue);
      runtime.dispose();
    });
  });

  group('runAudimusGuarded', () {
    late FlutterExceptionHandler? originalFlutter;
    late bool Function(Object, StackTrace)? originalDispatcher;

    setUp(() {
      originalFlutter = FlutterError.onError;
      originalDispatcher = PlatformDispatcher.instance.onError;
    });

    tearDown(() {
      FlutterError.onError = originalFlutter;
      PlatformDispatcher.instance.onError = originalDispatcher;
    });

    Future<AudimusRuntime?> start(
      AudimusSetup setup, {
      bool enabled = true,
      Future<void> Function(AudimusRuntime? runtime)? after,
    }) {
      final done = Completer<AudimusRuntime?>();
      runAudimusGuarded((starter) async {
        final runtime = await starter(setup);
        await after?.call(runtime);
        done.complete(runtime);
      }, enabled: enabled);
      return done.future;
    }

    test('disabled hands the body a starter that gives nothing', () async {
      final store = MemoryStore();

      final runtime = await start(_setup(store: store), enabled: false);

      expect(runtime, isNull);
      expect(store.snapshot, isEmpty);
    });

    test('an empty endpoint starts nothing', () async {
      expect(await start(_setup(endpoint: '')), isNull);
    });

    test('starts the runtime, installs the handlers and refreshes', () async {
      final runtime = await start(_setup(store: MemoryStore()));

      expect(runtime, isNotNull);
      expect(FlutterError.onError, isNotNull);
      expect(runtime!.status.value.waiting, 0);
      runtime.dispose();
    });

    test('a crash left from the last run is offered again', () async {
      final store = MemoryStore();
      await PendingCrashStore(store).write(
        const CrashInfo(errorType: 'Seeded', stackTrace: '#0 a (a.dart:1)'),
      );

      final runtime = await start(_setup(store: store));

      expect(runtime!.crashPrompt.value!.errorType, 'Seeded');
      runtime.dispose();
    });

    test('an unhandled async error becomes a crash', () async {
      final runtime = await start(
        _setup(store: MemoryStore()),
        after: (runtime) async {
          scheduleMicrotask(() => throw StateError('unhandled'));
          for (var i = 0; i < 50; i++) {
            if (runtime!.crashPrompt.value != null) {
              return;
            }
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        },
      );

      expect(runtime!.crashPrompt.value!.errorType, 'StateError');
      runtime.dispose();
    });

    test(
      'a start that fails is logged and gives nothing',
      () async {
        final runtime = await start(
          _setup(directory: () async => throw StateError('no directory')),
        );

        expect(runtime, isNull);
      },
      skip: kIsWeb ? 'the web store ignores the directory' : false,
    );
  });
}
