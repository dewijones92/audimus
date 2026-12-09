import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:flutter/foundation.dart';

typedef CrashSink = void Function(CrashInfo crash);

typedef CrashHandlerRestore = void Function();

const int defaultCrashesPerSession = 3;

const Set<String> defaultBenignLibraries = {'image resource service'};

String crashErrorType(Object error) => error.runtimeType.toString();

String crashSignature(CrashInfo crash) {
  final firstFrame = (crash.stackTrace ?? '')
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  return '${crash.errorType}|$firstFrame';
}

bool isBenignError({
  bool silent = false,
  String? library,
  Set<String> benignLibraries = defaultBenignLibraries,
}) => silent || benignLibraries.contains(library);

class CrashCapture {
  CrashCapture({
    required this.onCrash,
    required this.log,
    this.maxPerSession = defaultCrashesPerSession,
    this.benignLibraries = defaultBenignLibraries,
  });

  final CrashSink onCrash;
  final LogBuffer log;
  final int maxPerSession;
  final Set<String> benignLibraries;
  final Set<String> _seen = <String>{};
  int _reported = 0;

  int get reported => _reported;

  bool record(
    Object error,
    StackTrace? stack, {
    bool silent = false,
    String? library,
  }) {
    final type = crashErrorType(error);
    if (isBenignError(
      silent: silent,
      library: library,
      benignLibraries: benignLibraries,
    )) {
      log.add('crash ignored as benign: $type library=$library');
      return false;
    }
    final crash = CrashInfo(errorType: type, stackTrace: stack?.toString());
    if (!_seen.add(crashSignature(crash))) {
      log.add('crash not reported again this session: $type');
      return false;
    }
    if (_reported >= maxPerSession) {
      log.add('crash not reported, session limit reached: $type');
      return false;
    }
    _reported++;
    log.add('crash captured: $type');
    onCrash(crash);
    return true;
  }
}

CrashHandlerRestore installCrashHandlers(CrashCapture capture) {
  final previousFlutter = FlutterError.onError;
  final dispatcher = PlatformDispatcher.instance;
  final previousDispatcher = dispatcher.onError;

  FlutterError.onError = (details) {
    capture.record(
      details.exception,
      details.stack,
      silent: details.silent,
      library: details.library,
    );
    if (previousFlutter != null) {
      previousFlutter(details);
    } else {
      FlutterError.presentError(details);
    }
  };
  dispatcher.onError = (error, stack) {
    capture.record(error, stack);
    return previousDispatcher?.call(error, stack) ?? false;
  };

  return () {
    FlutterError.onError = previousFlutter;
    dispatcher.onError = previousDispatcher;
  };
}

ZoneSpecification logTeeZone(LogBuffer log) => ZoneSpecification(
  print: (self, parent, zone, line) {
    log.add(line);
    parent.print(zone, line);
  },
);
