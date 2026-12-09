import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:flutter/material.dart';

import 'button.dart';
import 'presentation.dart';
import 'runtime.dart';
import 'scope.dart';

abstract final class AudimusSettingsKeys {
  static const send = Key('audimus-settings-send');
  static const status = Key('audimus-settings-status');
  static const crashSwitch = Key('audimus-settings-crash-switch');
  static const receipts = Key('audimus-receipts');
}

String audimusStatusLine(
  AudimusStrings strings,
  AudimusStatus status, {
  EndpointStatus endpoint = EndpointStatus.ready,
}) {
  if (status.sending) {
    return strings.outboxSending;
  }
  if (status.waiting > 0) {
    if (endpoint != EndpointStatus.ready) {
      return strings.sheetSavedNotConfigured;
    }
    return strings.outboxWaitingLong(count: status.waiting);
  }
  if (status.receipts.isEmpty) {
    return strings.receiptEmpty;
  }
  return strings.outboxAllSent;
}

class AudimusSettingsSection extends StatelessWidget {
  const AudimusSettingsSection({
    super.key,
    this.runtime,
    this.presentation,
    this.supportRow = const SizedBox.shrink(),
  });

  final AudimusRuntime? runtime;
  final AudimusPresentation? presentation;
  final Widget supportRow;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveAudimusRuntime(context, runtime);
    if (resolved == null) {
      return supportRow;
    }
    final look = resolveAudimusPresentation(context, presentation);
    final strings = resolved.client.strings;
    final text = Theme.of(context).textTheme;
    return ValueListenableBuilder<AudimusStatus>(
      valueListenable: resolved.status,
      builder: (context, status, _) {
        final send = audimusEntryLabel(resolved);
        final line = splitLeadingEmoji(
          audimusStatusLine(
            strings,
            status,
            endpoint: resolved.client.endpointStatus,
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
              child: Text(strings.receiptListTitle, style: text.titleLarge),
            ),
            KeyedSubtree(
              key: AudimusSettingsKeys.send,
              child: look.row(
                context,
                emoji: send.emoji,
                label: send.text,
                onTap:
                    () => openAudimus(
                      context,
                      resolved,
                      entryPoint: EntryPoint.settings,
                      presentation: look,
                    ),
              ),
            ),
            supportRow,
            KeyedSubtree(
              key: AudimusSettingsKeys.status,
              child: look.row(
                context,
                emoji: line.emoji,
                label: line.text,
                onTap: () {
                  if (status.waiting > 0) {
                    unawaited(resolved.drain(DrainTrigger.tap));
                  }
                  unawaited(
                    showAudimusReceipts(context, resolved, presentation: look),
                  );
                },
              ),
            ),
            look.card(
              context,
              tone: AudimusTone.neutral,
              child: SwitchListTile(
                key: AudimusSettingsKeys.crashSwitch,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  strings.askOnceSettingsLabel,
                  style: text.titleSmall,
                ),
                subtitle: Text(
                  status.crashChoice == CrashChoice.always
                      ? strings.askOnceSettingsOn
                      : strings.askOnceSettingsOff,
                  style: text.bodySmall,
                ),
                value: status.crashChoice == CrashChoice.always,
                onChanged:
                    (on) => unawaited(
                      resolved.answerCrashQuestion(
                        on ? CrashChoice.always : CrashChoice.never,
                      ),
                    ),
              ),
            ),
          ],
        );
      },
    );
  }
}

Future<void> showAudimusReceipts(
  BuildContext context,
  AudimusRuntime runtime, {
  AudimusPresentation? presentation,
  AudimusUrlOpener? openUrl,
}) {
  unawaited(runtime.refreshReceipts());
  final look = resolveAudimusPresentation(context, presentation);
  return look.sheet(
    context,
    (sheetContext) => AudimusReceiptList(
      runtime: runtime,
      presentation: look,
      openUrl: openUrl,
    ),
  );
}

class AudimusReceiptList extends StatelessWidget {
  const AudimusReceiptList({
    super.key,
    required this.runtime,
    this.presentation = const AudimusPresentation(),
    this.openUrl,
  });

  final AudimusRuntime runtime;
  final AudimusPresentation presentation;
  final AudimusUrlOpener? openUrl;

  @override
  Widget build(BuildContext context) {
    final strings = runtime.client.strings;
    final title = splitLeadingEmoji(strings.receiptListTitle);
    final opener = openUrl ?? runtime.openUrl;
    return ValueListenableBuilder<AudimusStatus>(
      valueListenable: runtime.status,
      builder:
          (context, status, _) => Column(
            key: AudimusSettingsKeys.receipts,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              presentation.header(
                context,
                emoji: title.emoji,
                title: title.text,
                tone: AudimusTone.primary,
              ),
              const SizedBox(height: 16),
              if (status.waiting > 0) ...[
                Text(
                  strings.outboxWaiting(count: status.waiting),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
              ],
              if (status.receipts.isEmpty)
                Text(strings.receiptEmpty)
              else
                for (final receipt in status.receipts)
                  _ReceiptTile(
                    receipt: receipt,
                    line: runtime.client.receiptText(receipt),
                    tooltip: strings.tipReceiptOpenIssue,
                    presentation: presentation,
                    openUrl: opener,
                  ),
            ],
          ),
    );
  }
}

class _ReceiptTile extends StatelessWidget {
  const _ReceiptTile({
    required this.receipt,
    required this.line,
    required this.tooltip,
    required this.presentation,
    required this.openUrl,
  });

  final Receipt receipt;
  final String line;
  final String tooltip;
  final AudimusPresentation presentation;
  final AudimusUrlOpener? openUrl;

  @override
  Widget build(BuildContext context) {
    final address = receipt.issueUrl;
    final opener = openUrl;
    final VoidCallback? open =
        address != null && opener != null
            ? () => unawaited(opener(Uri.parse(address)))
            : null;
    final title = receipt.title;
    final refused = receipt.state == ReceiptState.refused;
    final refusal = refused ? receipt.refusal : null;
    final note = refused ? receipt.note : null;
    final small = Theme.of(context).textTheme.bodySmall;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null && title.isNotEmpty)
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        Text(line),
        if (refusal != null && refusal.isNotEmpty)
          Text(
            refusal,
            key: Key('audimus-receipt-refusal-${receipt.key}'),
            style: small,
          ),
        if (note != null && note.isNotEmpty)
          Text(
            note,
            key: Key('audimus-receipt-note-${receipt.key}'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: small?.copyWith(color: muted),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: KeyedSubtree(
        key: Key('audimus-receipt-${receipt.key}'),
        child: presentation.card(
          context,
          tone: AudimusTone.neutral,
          onTap: open,
          child: open == null ? body : Tooltip(message: tooltip, child: body),
        ),
      ),
    );
  }
}
