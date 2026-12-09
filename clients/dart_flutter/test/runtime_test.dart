import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_world.dart';

const CrashInfo _crash = CrashInfo(
  errorType: 'StateError',
  stackTrace: '#0 a (a.dart:1)',
);

Future<void> _idle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  group('AudimusStatus', () {
    test('starts empty', () {
      const status = AudimusStatus();

      expect(status.waiting, 0);
      expect(status.sending, isFalse);
      expect(status.receipts, isEmpty);
      expect(status.crashChoice, CrashChoice.unset);
    });

    test('copyWith changes only what is given', () {
      final changed = const AudimusStatus().copyWith(
        waiting: 2,
        crashChoice: CrashChoice.always,
      );

      expect(changed.waiting, 2);
      expect(changed.crashChoice, CrashChoice.always);
      expect(changed.sending, isFalse);
    });
  });

  group('refresh', () {
    test('reports what is waiting', () async {
      final world = AudimusTestWorld(offline: true);
      await world.save('a note');

      await world.runtime.refresh();

      expect(world.runtime.status.value.waiting, 1);
    });

    test('passes the stored crash choice on', () async {
      final choices = <CrashChoice>[];
      final world = AudimusTestWorld(onCrashChoice: choices.add);
      await world.client.setCrashChoice(CrashChoice.always);

      await world.runtime.refresh();

      expect(choices, [CrashChoice.always]);
      expect(world.runtime.status.value.crashChoice, CrashChoice.always);
    });
  });

  group('drain', () {
    test('sends what is waiting and shows the receipt', () async {
      final world = AudimusTestWorld();
      await world.save('a note');

      final result = await world.runtime.drain(DrainTrigger.tap);

      expect(result!.accepted, 1);
      expect(world.reports, hasLength(1));
      final status = world.runtime.status.value;
      expect(status.waiting, 0);
      expect(status.sending, isFalse);
      expect(status.receipts.single.state, ReceiptState.live);
    });

    test('offline keeps the report and says why it stopped', () async {
      final world = AudimusTestWorld(offline: true);
      await world.save('a note');

      final result = await world.runtime.drain(DrainTrigger.tap);

      expect(result!.stop, DrainStop.offline);
      expect(world.runtime.status.value.waiting, 1);
      expect(world.runtime.status.value.sending, isFalse);
    });

    test('sending is true while a drain is in flight', () async {
      final world = AudimusTestWorld();
      await world.save('a note');
      final seen = <bool>[];
      world.runtime.status.addListener(
        () => seen.add(world.runtime.status.value.sending),
      );

      await world.runtime.drain(DrainTrigger.tap);

      expect(seen.first, isTrue);
      expect(seen.last, isFalse);
    });
  });

  group('submit', () {
    test('attaches the screenshot only when it is ticked', () async {
      final world = AudimusTestWorld();
      final ticked = (await world.client.openSheet())
          .withNote('one')
          .withScreenshot(true);
      final unticked = (await world.client.openSheet()).withNote('two');

      await world.runtime.submit(ticked, screenshot: testScreenshot);
      await world.runtime.submit(unticked, screenshot: testScreenshot);
      await world.runtime.drain(DrainTrigger.tap);

      expect(world.reports, hasLength(2));
      expect(world.attachments, hasLength(1));
      expect(world.attachments.single['kind'], 'screenshot');
    });

    test('attaches diagnostics with the route when ticked', () async {
      final world = AudimusTestWorld();
      final state = (await world.client.openSheet())
          .withNote('a note')
          .withDiagnostics(true);

      await world.runtime.submit(state, route: '/settings');
      await world.runtime.drain(DrainTrigger.tap);

      final diagnostics =
          world.attachments.single['diagnostics']! as Map<String, Object?>;
      expect(diagnostics['route'], '/settings');
      expect(diagnostics['app'], testApp);
    });

    test(
      'passes the crash stack to diagnostics but not to the sheet',
      () async {
        final world = AudimusTestWorld();
        final state = (await world.client.openSheet(
          crash: const CrashInfo(errorType: 'StateError'),
        )).withNote('what I was doing').withDiagnostics(true);

        await world.runtime.submit(state, crash: _crash);
        await world.runtime.drain(DrainTrigger.tap);

        final diagnostics =
            world.attachments.single['diagnostics']! as Map<String, Object?>;
        expect(diagnostics['crashStack'], _crash.stackTrace);
      },
    );

    test('diagnostics that cannot be built are left out and logged', () async {
      final world = AudimusTestWorld(
        diagnostics: (crash, route) async => throw StateError('broken'),
      );
      final state = (await world.client.openSheet())
          .withNote('a note')
          .withDiagnostics(true);

      await world.runtime.submit(state);
      await world.runtime.drain(DrainTrigger.tap);

      expect(world.reports, hasLength(1));
      expect(world.attachments, isEmpty);
      expect(
        world.client.log.lines().any(
          (l) => l.contains('diagnostics not attached'),
        ),
        isTrue,
      );
    });

    test('a failed save is thrown to the caller', () async {
      final world = AudimusTestWorld()..failSaves = true;
      final state = (await world.client.openSheet()).withNote('a note');

      await expectLater(
        world.runtime.submit(state),
        throwsA(isA<SaveFailedException>()),
      );
    });

    test('refreshes the status after saving', () async {
      final world = AudimusTestWorld(offline: true);

      await world.save('a note');

      expect(world.runtime.status.value.waiting, 1);
    });
  });

  group('handleCrash', () {
    test('with no choice it keeps the crash and asks', () async {
      final world = AudimusTestWorld();

      await world.runtime.handleCrash(_crash);

      expect(world.runtime.crashPrompt.value, same(_crash));
      expect((await world.pending.read())!.errorType, 'StateError');
      expect(world.reports, isEmpty);
    });

    test('with always it sends the crash and keeps nothing', () async {
      final world = AudimusTestWorld();
      await world.client.setCrashChoice(CrashChoice.always);

      await world.runtime.handleCrash(_crash);
      await _idle();

      expect(world.reports.single['kind'], 'crash');
      expect(world.reports.single['automatic'], isTrue);
      expect(world.reports.single['exception'], 'StateError');
      expect(world.runtime.crashPrompt.value, isNull);
      expect(await world.pending.read(), isNull);
    });

    test('with never it sends and keeps nothing', () async {
      final world = AudimusTestWorld();
      await world.client.setCrashChoice(CrashChoice.never);

      await world.runtime.handleCrash(_crash);
      await _idle();

      expect(world.requests, isEmpty);
      expect(world.runtime.crashPrompt.value, isNull);
      expect(await world.pending.read(), isNull);
    });

    test('with always but no room to save it keeps it for next time', () async {
      final world = AudimusTestWorld();
      await world.client.setCrashChoice(CrashChoice.always);
      world.failSaves = true;

      await world.runtime.handleCrash(_crash);

      expect((await world.pending.read())!.errorType, 'StateError');
      expect(world.runtime.crashPrompt.value, isNull);
    });

    test('an error captured from the app reaches the same path', () async {
      final world = AudimusTestWorld();

      world.runtime.capture.record(StateError('boom'), StackTrace.current);
      await _idle();

      expect(world.runtime.crashPrompt.value!.errorType, 'StateError');
    });
  });

  group('restorePendingCrash', () {
    test('does nothing when nothing is pending', () async {
      final world = AudimusTestWorld();

      await world.runtime.restorePendingCrash();

      expect(world.runtime.crashPrompt.value, isNull);
      expect(world.requests, isEmpty);
    });

    test('with no choice it asks again', () async {
      final world = AudimusTestWorld();
      await world.pending.write(_crash);

      await world.runtime.restorePendingCrash();

      expect(world.runtime.crashPrompt.value!.errorType, 'StateError');
      expect(world.runtime.crashPrompt.value!.stackTrace, _crash.stackTrace);
    });

    test('with always it sends and clears', () async {
      final world = AudimusTestWorld();
      await world.client.setCrashChoice(CrashChoice.always);
      await world.pending.write(_crash);

      await world.runtime.restorePendingCrash();
      await _idle();

      expect(world.reports, hasLength(1));
      expect(await world.pending.read(), isNull);
    });

    test('with never it clears without sending', () async {
      final world = AudimusTestWorld();
      await world.client.setCrashChoice(CrashChoice.never);
      await world.pending.write(_crash);

      await world.runtime.restorePendingCrash();

      expect(world.requests, isEmpty);
      expect(await world.pending.read(), isNull);
    });

    test('with always but unable to save it stays pending', () async {
      final world = AudimusTestWorld();
      await world.client.setCrashChoice(CrashChoice.always);
      await world.pending.write(_crash);
      world.failSaves = true;

      await world.runtime.restorePendingCrash();

      expect(await world.pending.read(), isNotNull);
    });
  });

  group('crash prompt', () {
    test('resolving it clears the prompt and the pending crash', () async {
      final world = AudimusTestWorld();
      await world.runtime.handleCrash(_crash);

      await world.runtime.resolveCrashPrompt(_crash);

      expect(world.runtime.crashPrompt.value, isNull);
      expect(await world.pending.read(), isNull);
    });

    test('a newer crash is not cleared by an older sheet closing', () async {
      final world = AudimusTestWorld();
      const newer = CrashInfo(errorType: 'RangeError');
      await world.runtime.handleCrash(_crash);
      await world.runtime.handleCrash(newer);

      await world.runtime.resolveCrashPrompt(_crash);

      expect(world.runtime.crashPrompt.value, same(newer));
      expect((await world.pending.read())!.errorType, 'RangeError');
    });
  });

  group('answerCrashQuestion', () {
    test('yes saves the choice and sends the crash', () async {
      final world = AudimusTestWorld();
      await world.pending.write(_crash);

      await world.runtime.answerCrashQuestion(
        CrashChoice.always,
        crash: _crash,
      );
      await _idle();

      expect(await world.client.crashChoice(), CrashChoice.always);
      expect(world.reports, hasLength(1));
      expect(await world.pending.read(), isNull);
      expect(world.runtime.status.value.crashChoice, CrashChoice.always);
    });

    test('no saves the choice, sends nothing and forgets the crash', () async {
      final world = AudimusTestWorld();
      await world.runtime.handleCrash(_crash);
      expect(await world.pending.read(), isNotNull);

      await world.runtime.answerCrashQuestion(CrashChoice.never, crash: _crash);

      expect(await world.client.crashChoice(), CrashChoice.never);
      expect(world.requests, isEmpty);
      expect(await world.pending.read(), isNull);
      expect(world.runtime.crashPrompt.value, isNull);
    });

    test('never from settings forgets a crash and the prompt', () async {
      final world = AudimusTestWorld();
      await world.pending.write(_crash);
      world.runtime.crashPrompt.value = _crash;

      await world.runtime.answerCrashQuestion(CrashChoice.never);

      expect(await world.client.crashChoice(), CrashChoice.never);
      expect(await world.pending.read(), isNull);
      expect(world.runtime.crashPrompt.value, isNull);
    });

    test('with no crash it only saves the choice', () async {
      final world = AudimusTestWorld();

      await world.runtime.answerCrashQuestion(CrashChoice.always);
      await _idle();

      expect(await world.client.crashChoice(), CrashChoice.always);
      expect(world.requests, isEmpty);
    });

    test(
      'a choice that cannot be saved sends nothing and keeps the crash',
      () async {
        final world = AudimusTestWorld();
        await world.pending.write(_crash);
        world.failSaves = true;

        await world.runtime.answerCrashQuestion(
          CrashChoice.always,
          crash: _crash,
        );

        expect(world.requests, isEmpty);
        expect(await world.pending.read(), isNotNull);
        expect(
          world.client.log.lines().any(
            (l) => l.contains('crash choice not saved'),
          ),
          isTrue,
        );
      },
    );
  });

  group('pollOnce', () {
    test('does nothing when nothing is waiting', () async {
      final world = AudimusTestWorld();

      await world.runtime.pollOnce();

      expect(world.requests, isEmpty);
    });

    test('drains what is waiting', () async {
      final world = AudimusTestWorld();
      await world.save('a note');

      await world.runtime.pollOnce();

      expect(world.reports, hasLength(1));
    });

    test('skips an endpoint that is not set up, and says so', () async {
      final world = AudimusTestWorld(endpoint: '');
      await world.save('a note');

      await world.runtime.pollOnce();

      expect(world.requests, isEmpty);
      expect(
        world.client.log.lines().any((l) => l.contains('poll skipped')),
        isTrue,
      );
    });

    test('after going offline it waits for a connectivity probe', () async {
      final probes = <Uri>[];
      var online = false;
      final world = AudimusTestWorld(
        offline: true,
        looksOnline: (endpoint) async {
          probes.add(endpoint);
          return online;
        },
      );
      await world.save('a note');
      await world.runtime.drain(DrainTrigger.launch);

      await world.runtime.pollOnce();
      expect(probes, hasLength(1));
      expect(world.reports, isEmpty);

      online = true;
      world.offline = false;
      await world.runtime.pollOnce();

      expect(probes, hasLength(2));
      expect(probes.first.host, 'feedback.example.test');
      expect(world.reports, hasLength(1));
    });
  });

  group('background', () {
    test('coming back online drains', () async {
      void Function()? onOnline;
      var stopped = 0;
      final world = AudimusTestWorld(
        listenOnline: (callback) {
          onOnline = callback;
          return () => stopped++;
        },
      );
      await world.save('a note');

      world.runtime.startBackground();
      onOnline!();
      await _until(() => world.reports.isNotEmpty);

      expect(world.reports, hasLength(1));
      world.runtime.stopBackground();
      expect(stopped, 1);
    });

    test('starting twice listens once', () async {
      var listens = 0;
      final world = AudimusTestWorld(
        listenOnline: (callback) {
          listens++;
          return () {};
        },
      );

      world.runtime
        ..startBackground()
        ..startBackground()
        ..stopBackground();

      expect(listens, 1);
    });

    test('the poll timer drains on its interval', () async {
      final world = AudimusTestWorld(
        pollInterval: const Duration(milliseconds: 20),
      );
      await world.save('a note');

      world.runtime.startBackground();
      await _until(() => world.reports.isNotEmpty);
      world.runtime.stopBackground();

      expect(world.reports, hasLength(1));
    });

    test('stopping twice is harmless', () {
      final world = AudimusTestWorld();

      world.runtime
        ..startBackground()
        ..stopBackground()
        ..stopBackground();
    });
  });

  group('handlers', () {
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

    test('installing twice installs once and dispose restores', () {
      final world = AudimusTestWorld();
      final before = FlutterError.onError;

      world.runtime
        ..installHandlers()
        ..installHandlers();
      expect(FlutterError.onError, isNot(same(before)));

      world.runtime.dispose();
      expect(FlutterError.onError, same(before));
    });

    test('a framework error becomes a crash prompt', () async {
      final world = AudimusTestWorld();
      world.runtime.installHandlers();

      FlutterError.onError!(
        FlutterErrorDetails(
          exception: StateError('boom'),
          stack: StackTrace.current,
          silent: true,
        ),
      );
      expect(world.runtime.crashPrompt.value, isNull);

      FlutterError.onError!(
        FlutterErrorDetails(
          exception: ArgumentError('loud'),
          stack: StackTrace.current,
          library: 'example library',
        ),
      );
      await _idle();

      expect(world.runtime.crashPrompt.value!.errorType, 'ArgumentError');
      world.runtime.dispose();
    });
  });
}
