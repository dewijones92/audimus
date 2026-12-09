import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:flutter/widgets.dart';

import 'connectivity.dart';
import 'crash_capture.dart';
import 'pending_crash_store.dart';
import 'screenshot.dart';

typedef AudimusDiagnosticsBuilder =
    Future<Map<String, Object?>> Function(CrashInfo? crash, String? route);

typedef AudimusOnlineProbe = Future<bool> Function(Uri endpoint);

typedef AudimusOnlineListener =
    void Function() Function(void Function() onOnline);

typedef AudimusUrlOpener = Future<void> Function(Uri url);

typedef AudimusRouteReader = String? Function(BuildContext context);

typedef AudimusCrashChoiceListener = void Function(CrashChoice choice);

const Duration defaultAudimusPollInterval = Duration(seconds: 60);

@immutable
class AudimusStatus {
  const AudimusStatus({
    this.waiting = 0,
    this.sending = false,
    this.receipts = const <Receipt>[],
    this.crashChoice = CrashChoice.unset,
  });

  final int waiting;
  final bool sending;
  final List<Receipt> receipts;
  final CrashChoice crashChoice;

  AudimusStatus copyWith({
    int? waiting,
    bool? sending,
    List<Receipt>? receipts,
    CrashChoice? crashChoice,
  }) => AudimusStatus(
    waiting: waiting ?? this.waiting,
    sending: sending ?? this.sending,
    receipts: receipts ?? this.receipts,
    crashChoice: crashChoice ?? this.crashChoice,
  );
}

class AudimusRuntime {
  AudimusRuntime({
    required this.client,
    required this.diagnostics,
    required this.pendingCrashes,
    this.openUrl,
    this.routeOf,
    this.onCrashChoice,
    AudimusScreenshotCapturer? captureScreenshot,
    AudimusOnlineProbe? looksOnline,
    AudimusOnlineListener? listenOnline,
    this.pollInterval = defaultAudimusPollInterval,
    int maxCrashesPerSession = defaultCrashesPerSession,
    Set<String> benignLibraries = defaultBenignLibraries,
    double screenshotMaxPixelRatio = defaultScreenshotMaxPixelRatio,
  }) : _captureScreenshot =
           captureScreenshot ??
           ((boundary) => captureBoundaryScreenshot(
             boundary,
             log: client.log,
             maxPixelRatio: screenshotMaxPixelRatio,
           )),
       _looksOnline = looksOnline ?? audimusLooksOnline,
       _listenOnline = listenOnline ?? listenForAudimusOnline {
    capture = CrashCapture(
      onCrash: (crash) => unawaited(handleCrash(crash)),
      log: client.log,
      maxPerSession: maxCrashesPerSession,
      benignLibraries: benignLibraries,
    );
  }

  final AudimusClient client;
  final AudimusDiagnosticsBuilder diagnostics;
  final PendingCrashStore pendingCrashes;
  final AudimusUrlOpener? openUrl;
  final AudimusRouteReader? routeOf;
  final AudimusCrashChoiceListener? onCrashChoice;
  final Duration pollInterval;
  final AudimusScreenshotCapturer _captureScreenshot;
  final AudimusOnlineProbe _looksOnline;
  final AudimusOnlineListener _listenOnline;

  late final CrashCapture capture;
  final GlobalKey boundaryKey = GlobalKey(debugLabel: 'audimus-boundary');
  final ValueNotifier<AudimusStatus> status = ValueNotifier<AudimusStatus>(
    const AudimusStatus(),
  );
  final ValueNotifier<CrashInfo?> crashPrompt = ValueNotifier<CrashInfo?>(null);
  bool sheetOpen = false;

  DrainStop? _lastStop;
  Timer? _poll;
  void Function()? _stopListening;
  void Function()? _restoreHandlers;

  void installHandlers() {
    _restoreHandlers ??= installCrashHandlers(capture);
  }

  Future<void> refresh() async {
    final waiting = await client.waitingCount();
    final receipts = await client.receipts();
    final choice = await client.crashChoice();
    onCrashChoice?.call(choice);
    status.value = status.value.copyWith(
      waiting: waiting,
      receipts: receipts,
      crashChoice: choice,
    );
  }

  Future<DrainResult?> drain(DrainTrigger trigger) async {
    status.value = status.value.copyWith(sending: true);
    try {
      final result = await client.drain(trigger);
      _lastStop = result.stop;
      if (result.accepted > 0) {
        await client.refreshReceipts();
      }
      return result;
    } on Object catch (error) {
      client.log.add('drain ${trigger.name} failed: ${error.runtimeType}');
      return null;
    } finally {
      status.value = status.value.copyWith(sending: false);
      try {
        await refresh();
      } on Object catch (error) {
        client.log.add('status refresh failed: ${error.runtimeType}');
      }
    }
  }

  Future<void> refreshReceipts() async {
    try {
      await client.refreshReceipts();
      await refresh();
    } on Object catch (error) {
      client.log.add('receipt refresh failed: ${error.runtimeType}');
    }
  }

  Future<ScreenshotPart?> screenshot() => _captureScreenshot(boundaryKey);

  Future<SubmitResult> submit(
    SheetState state, {
    ScreenshotPart? screenshot,
    CrashInfo? crash,
    String? route,
  }) async {
    final result = await client.submit(
      state,
      screenshots: [
        if (state.includeScreenshot && screenshot != null) screenshot,
      ],
      diagnostics:
          state.includeDiagnostics
              ? await _buildDiagnostics(crash, route)
              : null,
    );
    await refresh();
    return result;
  }

  Future<Map<String, Object?>?> _buildDiagnostics(
    CrashInfo? crash,
    String? route,
  ) async {
    try {
      return await diagnostics(crash, route);
    } on Object catch (error) {
      client.log.add('diagnostics not attached: ${error.runtimeType}');
      return null;
    }
  }

  Future<void> handleCrash(CrashInfo crash) async {
    try {
      final choice = await client.crashChoice();
      switch (choice) {
        case CrashChoice.always:
          await _sendCrash(crash);
        case CrashChoice.never:
          client.log.add('crash not sent: choice is never');
        case CrashChoice.unset:
          await pendingCrashes.write(crash);
          crashPrompt.value = crash;
      }
    } on Object catch (error) {
      client.log.add('crash handling failed: ${error.runtimeType}');
    }
  }

  Future<void> restorePendingCrash() async {
    try {
      final crash = await pendingCrashes.read();
      if (crash == null) {
        return;
      }
      final choice = await client.crashChoice();
      switch (choice) {
        case CrashChoice.always:
          if (await _sendCrash(crash)) {
            await pendingCrashes.clear();
          }
        case CrashChoice.never:
          await pendingCrashes.clear();
        case CrashChoice.unset:
          crashPrompt.value = crash;
      }
    } on Object catch (error) {
      client.log.add('pending crash restore failed: ${error.runtimeType}');
    }
  }

  Future<void> answerCrashQuestion(
    CrashChoice choice, {
    CrashInfo? crash,
  }) async {
    try {
      await client.setCrashChoice(choice);
    } on Object catch (error) {
      client.log.add('crash choice not saved: ${error.runtimeType}');
    }
    if (choice == CrashChoice.never) {
      await _forgetPendingCrash();
    }
    if (choice == CrashChoice.always && crash != null) {
      if (await _sendCrash(crash, keepIfNotSaved: false)) {
        await pendingCrashes.clear();
      }
    }
    await refresh();
  }

  Future<void> _forgetPendingCrash() async {
    crashPrompt.value = null;
    try {
      await pendingCrashes.clear();
    } on Object catch (error) {
      client.log.add('pending crash not cleared: ${error.runtimeType}');
    }
  }

  Future<bool> _sendCrash(CrashInfo crash, {bool keepIfNotSaved = true}) async {
    final key = await client.sendCrashAutomatically(crash);
    if (key != null) {
      unawaited(drain(DrainTrigger.afterSend));
      return true;
    }
    client.log.add('automatic crash report was not saved');
    if (keepIfNotSaved) {
      await pendingCrashes.write(crash);
    }
    return false;
  }

  Future<void> resolveCrashPrompt(CrashInfo shown) async {
    final current = crashPrompt.value;
    if (current == null) {
      return;
    }
    if (current != shown) {
      client.log.add('crash prompt kept: a newer crash arrived while open');
      return;
    }
    crashPrompt.value = null;
    await pendingCrashes.clear();
  }

  void startBackground() {
    _stopListening ??= _listenOnline(
      () => unawaited(drain(DrainTrigger.networkRestored)),
    );
    _poll ??= Timer.periodic(pollInterval, (_) => unawaited(pollOnce()));
  }

  void stopBackground() {
    _poll?.cancel();
    _poll = null;
    _stopListening?.call();
    _stopListening = null;
  }

  Future<void> pollOnce() async {
    if (status.value.waiting == 0 || status.value.sending) {
      return;
    }
    if (client.endpointStatus != EndpointStatus.ready) {
      client.log.add('poll skipped: endpoint ${client.endpointStatus.name}');
      return;
    }
    if (_lastStop == DrainStop.offline) {
      final online = await _looksOnline(Uri.parse(client.config.endpoint));
      client.log.add('connectivity probe: online=$online');
      if (online) {
        await drain(DrainTrigger.networkRestored);
      }
      return;
    }
    await drain(DrainTrigger.background);
  }

  void dispose() {
    stopBackground();
    _restoreHandlers?.call();
    _restoreHandlers = null;
    status.dispose();
    crashPrompt.dispose();
  }
}
