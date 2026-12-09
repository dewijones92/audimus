import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;

import 'crash_capture.dart';
import 'diagnostics.dart';
import 'install_id.dart';
import 'pending_crash_store.dart';
import 'runtime.dart';
import 'screenshot.dart';
import 'store.dart';
import 'store_location.dart';
import 'transport.dart';

typedef AudimusStarter = Future<AudimusRuntime?> Function(AudimusSetup setup);

final class AudimusSetup {
  const AudimusSetup({
    required this.endpoint,
    required this.app,
    required this.appVersion,
    required this.githubRepo,
    this.displayName,
    this.build,
    this.osVersion,
    this.device,
    this.trustedDevice = false,
    this.platform,
    this.nativeDirectory,
    this.storeName = defaultAudimusStoreName,
    this.store,
    this.send,
    this.openUrl,
    this.routeOf,
    this.diagnosticsExtras,
    this.onCrashChoice,
    this.strings = const AudimusStringsEn(),
    this.pollInterval = defaultAudimusPollInterval,
    this.maxCrashesPerSession = defaultCrashesPerSession,
    this.screenshotMaxPixelRatio = defaultScreenshotMaxPixelRatio,
  });

  final String endpoint;
  final String app;
  final String appVersion;
  final String githubRepo;
  final String? displayName;
  final String? build;
  final String? osVersion;
  final String? device;
  final bool trustedDevice;
  final ReportPlatform? platform;
  final AudimusDirectoryResolver? nativeDirectory;
  final String storeName;
  final AudimusStore? store;
  final SendFunction? send;
  final AudimusUrlOpener? openUrl;
  final AudimusRouteReader? routeOf;
  final FutureOr<Map<String, Object?>> Function()? diagnosticsExtras;
  final AudimusCrashChoiceListener? onCrashChoice;
  final AudimusStrings strings;
  final Duration pollInterval;
  final int maxCrashesPerSession;
  final double screenshotMaxPixelRatio;
}

ReportPlatform audimusPlatform({
  required bool isWeb,
  required TargetPlatform target,
}) {
  if (isWeb) {
    return ReportPlatform.web;
  }
  return switch (target) {
    TargetPlatform.android => ReportPlatform.android,
    TargetPlatform.iOS => ReportPlatform.ios,
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => ReportPlatform.desktop,
    TargetPlatform.fuchsia => ReportPlatform.other,
  };
}

Future<AudimusRuntime?> createAudimusRuntime(
  AudimusSetup setup, {
  LogBuffer? log,
}) async {
  if (setup.endpoint.isEmpty) {
    return null;
  }
  final buffer = log ?? LogBuffer();
  final store =
      setup.store ??
      await openAudimusStore(
        nativeDirectory: setup.nativeDirectory,
        name: setup.storeName,
        log: buffer,
      );
  final platform =
      setup.platform ??
      audimusPlatform(isWeb: kIsWeb, target: defaultTargetPlatform);
  final config = AudimusConfig(
    app: setup.app,
    displayName: setup.displayName,
    appVersion: setup.appVersion,
    build: setup.build,
    platform: platform,
    osVersion: setup.osVersion,
    endpoint: setup.endpoint,
    githubRepo: setup.githubRepo,
    installId: await audimusInstallId(store, log: buffer),
    trustedDevice: setup.trustedDevice,
  );
  final client = AudimusClient(
    config: config,
    store: store,
    send: setup.send ?? sendAudimusRequest,
    gzip: audimusGzip,
    log: buffer,
    strings: setup.strings,
  );
  return AudimusRuntime(
    client: client,
    pendingCrashes: PendingCrashStore(store),
    diagnostics: (crash, route) async {
      final view = WidgetsBinding.instance.platformDispatcher.views.firstOrNull;
      return buildAudimusDiagnostics(
        app: config.app,
        appVersion: config.appVersion,
        platform: platform.wire,
        log: buffer,
        build: config.build,
        osVersion: config.osVersion,
        device: setup.device,
        route: route,
        screenSize:
            view == null
                ? null
                : '${view.physicalSize.width.round()}x'
                    '${view.physicalSize.height.round()}',
        pixelRatio: view?.devicePixelRatio.toStringAsFixed(2),
        crashStack: crash?.stackTrace,
        extras:
            await setup.diagnosticsExtras?.call() ?? const <String, Object?>{},
      );
    },
    openUrl: setup.openUrl,
    routeOf: setup.routeOf,
    onCrashChoice: setup.onCrashChoice,
    pollInterval: setup.pollInterval,
    maxCrashesPerSession: setup.maxCrashesPerSession,
    screenshotMaxPixelRatio: setup.screenshotMaxPixelRatio,
  );
}

void runAudimusGuarded(
  Future<void> Function(AudimusStarter start) body, {
  bool enabled = true,
}) {
  if (!enabled) {
    unawaited(body((setup) async => null));
    return;
  }
  final log = LogBuffer();
  AudimusRuntime? runtime;
  runZonedGuarded(
    () {
      unawaited(
        body((setup) async {
          try {
            final created = await createAudimusRuntime(setup, log: log);
            runtime = created;
            created?.installHandlers();
            await created?.refresh();
            await created?.restorePendingCrash();
            return created;
          } on Object catch (error) {
            log.add('audimus did not start: ${error.runtimeType}');
            return runtime;
          }
        }),
      );
    },
    (error, stack) {
      debugPrint('unhandled ${crashErrorType(error)}: $error');
      runtime?.capture.record(error, stack);
    },
    zoneSpecification: logTeeZone(log),
  );
}
