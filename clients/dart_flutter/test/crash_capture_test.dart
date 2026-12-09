import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/crash_capture.dart'
    show crashSignature, defaultBenignLibraries, isBenignError;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Boom implements Exception {
  const _Boom();
}

StackTrace _stack(String frame) => StackTrace.fromString(frame);

void main() {
  group('CrashCapture', () {
    late List<CrashInfo> crashes;
    late LogBuffer log;
    late CrashCapture capture;

    setUp(() {
      crashes = <CrashInfo>[];
      log = LogBuffer();
      capture = CrashCapture(onCrash: crashes.add, log: log);
    });

    test('reports the error type and the stack trace', () {
      final reported = capture.record(const _Boom(), _stack('#0 a (a.dart:1)'));

      expect(reported, isTrue);
      expect(crashes.single.errorType, '_Boom');
      expect(crashes.single.stackTrace, '#0 a (a.dart:1)');
      expect(capture.reported, 1);
    });

    test('the same crash is reported once a session', () {
      capture
        ..record(const _Boom(), _stack('#0 a (a.dart:1)'))
        ..record(const _Boom(), _stack('#0 a (a.dart:1)'));

      expect(crashes, hasLength(1));
      expect(log.lines().last, contains('not reported again'));
    });

    test('different stacks of one type are different crashes', () {
      capture
        ..record(const _Boom(), _stack('#0 a (a.dart:1)'))
        ..record(const _Boom(), _stack('#0 b (b.dart:2)'));

      expect(crashes, hasLength(2));
    });

    test('stops at the per-session limit and logs why', () {
      final limited = CrashCapture(
        onCrash: crashes.add,
        log: log,
        maxPerSession: 2,
      );
      for (var i = 0; i < 4; i++) {
        limited.record(const _Boom(), _stack('#0 frame$i (f.dart:$i)'));
      }

      expect(crashes, hasLength(2));
      expect(log.lines().last, contains('session limit reached'));
    });

    test('a silent error is ignored as benign', () {
      expect(capture.record(const _Boom(), null, silent: true), isFalse);
      expect(crashes, isEmpty);
      expect(log.lines().single, contains('benign'));
    });

    test('a benign library is ignored and others are not', () {
      expect(
        capture.record(
          const _Boom(),
          null,
          library: defaultBenignLibraries.first,
        ),
        isFalse,
      );
      expect(capture.record(const _Boom(), null, library: 'widgets'), isTrue);
    });

    test('the benign libraries can be replaced', () {
      final custom = CrashCapture(
        onCrash: crashes.add,
        log: log,
        benignLibraries: const {'example library'},
      );

      expect(
        custom.record(const _Boom(), null, library: 'example library'),
        isFalse,
      );
      expect(
        custom.record(
          const _Boom(),
          null,
          library: defaultBenignLibraries.first,
        ),
        isTrue,
      );
    });

    test('a crash with no stack still has a signature', () {
      expect(capture.record(const _Boom(), null), isTrue);
      expect(crashes.single.stackTrace, isNull);
      expect(capture.record(const _Boom(), null), isFalse);
    });
  });

  group('crashSignature', () {
    test('uses the type and the first non-blank frame', () {
      const crash = CrashInfo(
        errorType: 'StateError',
        stackTrace: '\n  \n#0 first (a.dart:1)\n#1 second (b.dart:2)',
      );
      expect(crashSignature(crash), 'StateError|#0 first (a.dart:1)');
    });

    test('is the type alone when there is no stack', () {
      expect(
        crashSignature(const CrashInfo(errorType: 'StateError')),
        'StateError|',
      );
    });
  });

  group('isBenignError', () {
    test('is false by default', () => expect(isBenignError(), isFalse));

    test('is true when silent', () {
      expect(isBenignError(silent: true), isTrue);
    });
  });

  group('installCrashHandlers', () {
    late List<CrashInfo> crashes;
    late CrashCapture capture;
    late FlutterExceptionHandler? originalFlutter;
    late bool Function(Object, StackTrace)? originalDispatcher;

    setUp(() {
      crashes = <CrashInfo>[];
      capture = CrashCapture(onCrash: crashes.add, log: LogBuffer());
      originalFlutter = FlutterError.onError;
      originalDispatcher = PlatformDispatcher.instance.onError;
    });

    tearDown(() {
      FlutterError.onError = originalFlutter;
      PlatformDispatcher.instance.onError = originalDispatcher;
    });

    test('captures a framework error and still calls the previous handler', () {
      final forwarded = <FlutterErrorDetails>[];
      FlutterError.onError = forwarded.add;
      final restore = installCrashHandlers(capture);

      final details = FlutterErrorDetails(
        exception: const _Boom(),
        stack: _stack('#0 a (a.dart:1)'),
      );
      FlutterError.onError!(details);

      expect(crashes.single.errorType, '_Boom');
      expect(forwarded.single, same(details));
      restore();
    });

    test('ignores a silent framework error but still forwards it', () {
      final forwarded = <FlutterErrorDetails>[];
      FlutterError.onError = forwarded.add;
      final restore = installCrashHandlers(capture);

      FlutterError.onError!(
        const FlutterErrorDetails(exception: _Boom(), silent: true),
      );

      expect(crashes, isEmpty);
      expect(forwarded, hasLength(1));
      restore();
    });

    test('captures an uncaught platform error and defers on', () {
      var previousCalls = 0;
      PlatformDispatcher.instance.onError = (error, stack) {
        previousCalls++;
        return true;
      };
      final restore = installCrashHandlers(capture);

      final handled = PlatformDispatcher.instance.onError!(
        const _Boom(),
        _stack('#0 b (b.dart:2)'),
      );

      expect(handled, isTrue);
      expect(previousCalls, 1);
      expect(crashes.single.errorType, '_Boom');
      restore();
    });

    test('an unhandled platform error stays unhandled', () {
      PlatformDispatcher.instance.onError = null;
      final restore = installCrashHandlers(capture);

      expect(
        PlatformDispatcher.instance.onError!(const _Boom(), StackTrace.empty),
        isFalse,
      );
      restore();
    });

    test('restoring puts both previous handlers back', () {
      void previousFlutter(FlutterErrorDetails details) {}
      bool previousDispatcher(Object error, StackTrace stack) => false;
      FlutterError.onError = previousFlutter;
      PlatformDispatcher.instance.onError = previousDispatcher;

      installCrashHandlers(capture)();

      expect(FlutterError.onError, same(previousFlutter));
      expect(PlatformDispatcher.instance.onError, same(previousDispatcher));
    });
  });

  group('logTeeZone', () {
    test('copies printed lines into the log', () {
      final log = LogBuffer();

      runZoned(
        () => Zone.current.print('hello from the app'),
        zoneSpecification: logTeeZone(log),
      );

      expect(log.lines().single, contains('hello from the app'));
    });
  });
}
