import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:flutter/material.dart';

import 'presentation.dart';
import 'runtime.dart';
import 'scope.dart';
import 'sheet.dart';

class AudimusShell extends StatelessWidget {
  const AudimusShell({
    super.key,
    required this.runtime,
    required this.navigatorKey,
    required this.child,
    this.presentation = const AudimusPresentation(),
  });

  final AudimusRuntime? runtime;
  final GlobalKey<NavigatorState> navigatorKey;
  final AudimusPresentation presentation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final active = runtime;
    if (active == null) {
      return child;
    }
    return AudimusScope(
      runtime: active,
      presentation: presentation,
      child: RepaintBoundary(
        key: active.boundaryKey,
        child: AudimusLifecycle(
          runtime: active,
          navigatorKey: navigatorKey,
          presentation: presentation,
          child: child,
        ),
      ),
    );
  }
}

class AudimusLifecycle extends StatefulWidget {
  const AudimusLifecycle({
    super.key,
    required this.runtime,
    required this.navigatorKey,
    required this.child,
    this.presentation = const AudimusPresentation(),
  });

  final AudimusRuntime runtime;
  final GlobalKey<NavigatorState> navigatorKey;
  final AudimusPresentation presentation;
  final Widget child;

  @override
  State<AudimusLifecycle> createState() => _AudimusLifecycleState();
}

class _AudimusLifecycleState extends State<AudimusLifecycle>
    with WidgetsBindingObserver {
  AudimusRuntime get _runtime => widget.runtime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _runtime.crashPrompt.addListener(_showCrashPrompt);
    _runtime.startBackground();
    unawaited(_runtime.drain(DrainTrigger.launch));
    unawaited(_runtime.refreshReceipts());
    _showCrashPrompt();
  }

  @override
  void didUpdateWidget(AudimusLifecycle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.runtime, widget.runtime)) {
      oldWidget.runtime.crashPrompt.removeListener(_showCrashPrompt);
      oldWidget.runtime.stopBackground();
      _runtime.crashPrompt.addListener(_showCrashPrompt);
      _runtime.startBackground();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _runtime.crashPrompt.removeListener(_showCrashPrompt);
    _runtime.stopBackground();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    unawaited(_runtime.drain(DrainTrigger.launch));
    unawaited(_runtime.refreshReceipts());
  }

  void _showCrashPrompt() {
    final crash = _runtime.crashPrompt.value;
    if (crash == null || _runtime.sheetOpen) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _runtime.sheetOpen) {
        return;
      }
      final overlay = widget.navigatorKey.currentState?.overlay?.context;
      if (overlay == null || !overlay.mounted) {
        _runtime.client.log.add('crash prompt waiting: no navigator overlay');
        return;
      }
      unawaited(
        showAudimusSheet(
          overlay,
          _runtime,
          entryPoint: EntryPoint.crash,
          crash: crash,
          presentation: widget.presentation,
        ),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
