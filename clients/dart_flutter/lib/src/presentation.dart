import 'package:flutter/material.dart';

enum AudimusTone { primary, caution, neutral }

typedef AudimusSheetPresenter =
    Future<void> Function(BuildContext context, WidgetBuilder builder);

typedef AudimusHeaderBuilder =
    Widget Function(
      BuildContext context, {
      required String emoji,
      required String title,
      required AudimusTone tone,
      String? subtitle,
    });

typedef AudimusCardBuilder =
    Widget Function(
      BuildContext context, {
      required Widget child,
      required AudimusTone tone,
      VoidCallback? onTap,
    });

typedef AudimusButtonBuilder =
    Widget Function(
      BuildContext context, {
      required String label,
      required AudimusTone tone,
      VoidCallback? onPressed,
    });

typedef AudimusRowBuilder =
    Widget Function(
      BuildContext context, {
      required String emoji,
      required String label,
      VoidCallback? onTap,
    });

Color audimusToneColour(BuildContext context, AudimusTone tone) {
  final scheme = Theme.of(context).colorScheme;
  return switch (tone) {
    AudimusTone.primary => scheme.primaryContainer,
    AudimusTone.caution => scheme.tertiaryContainer,
    AudimusTone.neutral => scheme.surfaceContainerHighest,
  };
}

Future<void> presentAudimusSheet(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder:
          (sheetContext) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: builder(sheetContext),
          ),
    );

Widget buildAudimusHeader(
  BuildContext context, {
  required String emoji,
  required String title,
  required AudimusTone tone,
  String? subtitle,
}) {
  final text = Theme.of(context).textTheme;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (emoji.isNotEmpty) ...[
        CircleAvatar(
          backgroundColor: audimusToneColour(context, tone),
          child: Text(emoji),
        ),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.titleLarge),
            if (subtitle != null) Text(subtitle, style: text.bodyMedium),
          ],
        ),
      ),
    ],
  );
}

Widget buildAudimusCard(
  BuildContext context, {
  required Widget child,
  required AudimusTone tone,
  VoidCallback? onTap,
}) {
  final padded = Padding(padding: const EdgeInsets.all(14), child: child);
  return Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    color: audimusToneColour(context, tone),
    child: onTap == null ? padded : InkWell(onTap: onTap, child: padded),
  );
}

Widget buildAudimusButton(
  BuildContext context, {
  required String label,
  required AudimusTone tone,
  VoidCallback? onPressed,
}) {
  final text = Text(label);
  return tone == AudimusTone.neutral
      ? OutlinedButton(onPressed: onPressed, child: text)
      : FilledButton(onPressed: onPressed, child: text);
}

Widget buildAudimusRow(
  BuildContext context, {
  required String emoji,
  required String label,
  VoidCallback? onTap,
}) => ListTile(
  contentPadding: EdgeInsets.zero,
  leading:
      emoji.isEmpty ? null : Text(emoji, style: const TextStyle(fontSize: 24)),
  title: Text(label),
  onTap: onTap,
);

final class AudimusPresentation {
  const AudimusPresentation({
    this.sheet = presentAudimusSheet,
    this.header = buildAudimusHeader,
    this.card = buildAudimusCard,
    this.button = buildAudimusButton,
    this.row = buildAudimusRow,
  });

  final AudimusSheetPresenter sheet;
  final AudimusHeaderBuilder header;
  final AudimusCardBuilder card;
  final AudimusButtonBuilder button;
  final AudimusRowBuilder row;
}
