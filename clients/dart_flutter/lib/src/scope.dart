import 'package:flutter/widgets.dart';

import 'presentation.dart';
import 'runtime.dart';

class AudimusScope extends InheritedWidget {
  const AudimusScope({
    super.key,
    required this.runtime,
    required super.child,
    this.presentation = const AudimusPresentation(),
  });

  final AudimusRuntime runtime;
  final AudimusPresentation presentation;

  static AudimusScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AudimusScope>();

  @override
  bool updateShouldNotify(AudimusScope oldWidget) =>
      !identical(runtime, oldWidget.runtime) ||
      !identical(presentation, oldWidget.presentation);
}

AudimusRuntime? resolveAudimusRuntime(
  BuildContext context,
  AudimusRuntime? explicit,
) => explicit ?? AudimusScope.maybeOf(context)?.runtime;

AudimusPresentation resolveAudimusPresentation(
  BuildContext context,
  AudimusPresentation? explicit,
) =>
    explicit ??
    AudimusScope.maybeOf(context)?.presentation ??
    const AudimusPresentation();
