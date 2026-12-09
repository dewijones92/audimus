import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'presentation.dart';
import 'runtime.dart';
import 'scope.dart';
import 'sheet.dart';

String fitAudimusText(String text, int max) =>
    text.runes.length <= max
        ? text
        : String.fromCharCodes(text.runes.take(max));

ReportItem audimusReportItem({
  required String kind,
  required String id,
  required String title,
}) => ReportItem(
  kind: fitAudimusText(kind, SchemaLimits.reportItemKindMaxLength),
  id: fitAudimusText(id, SchemaLimits.reportItemIdMaxLength),
  title:
      title.isEmpty
          ? null
          : fitAudimusText(title, SchemaLimits.reportItemTitleMaxLength),
);

void openAudimus(
  BuildContext context,
  AudimusRuntime runtime, {
  EntryPoint entryPoint = EntryPoint.menu,
  ReportItem? item,
  AudimusPresentation? presentation,
}) {
  unawaited(
    showAudimusSheet(
      context,
      runtime,
      entryPoint: entryPoint,
      item: item,
      presentation: resolveAudimusPresentation(context, presentation),
    ),
  );
}

({String emoji, String text}) audimusEntryLabel(AudimusRuntime runtime) =>
    splitLeadingEmoji(
      runtime.client.strings.sheetTitle(app: runtime.client.config.appName),
    );

class AudimusButton extends StatelessWidget {
  const AudimusButton({
    super.key,
    this.runtime,
    this.presentation,
    this.entryPoint = EntryPoint.menu,
    this.item,
    this.icon = Icons.chat_bubble_outline_rounded,
    this.color,
    this.size = 26,
  });

  final AudimusRuntime? runtime;
  final AudimusPresentation? presentation;
  final EntryPoint entryPoint;
  final ReportItem? item;
  final IconData icon;
  final Color? color;
  final double size;

  static const buttonKey = Key('audimus-button');

  @override
  Widget build(BuildContext context) {
    final resolved = resolveAudimusRuntime(context, runtime);
    if (resolved == null) {
      return const SizedBox.shrink();
    }
    return IconButton(
      key: buttonKey,
      tooltip: resolved.client.strings.sheetTitle(
        app: resolved.client.config.appName,
      ),
      icon: Icon(icon, color: color, size: size),
      onPressed:
          () => openAudimus(
            context,
            resolved,
            entryPoint: item == null ? entryPoint : EntryPoint.item,
            item: item,
            presentation: presentation,
          ),
    );
  }
}

class AudimusItemTarget extends StatelessWidget {
  const AudimusItemTarget({
    super.key,
    required String this.kind,
    required String this.id,
    required String this.title,
    required this.child,
    this.runtime,
    this.presentation,
  }) : item = null;

  const AudimusItemTarget.forItem({
    super.key,
    required ReportItem this.item,
    required this.child,
    this.runtime,
    this.presentation,
  }) : kind = null,
       id = null,
       title = null;

  final String? kind;
  final String? id;
  final String? title;
  final ReportItem? item;
  final Widget child;
  final AudimusRuntime? runtime;
  final AudimusPresentation? presentation;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveAudimusRuntime(context, runtime);
    if (resolved == null) {
      return child;
    }
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: () {
        unawaited(HapticFeedback.mediumImpact());
        openAudimus(
          context,
          resolved,
          entryPoint: EntryPoint.item,
          item: item ?? audimusReportItem(kind: kind!, id: id!, title: title!),
          presentation: presentation,
        );
      },
      child: child,
    );
  }
}
