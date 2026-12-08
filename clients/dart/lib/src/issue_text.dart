import 'generated/models.g.dart';
import 'generated/protocol.g.dart';
import 'text.dart';

final RegExp _placeholder = RegExp(r'\{([A-Za-z0-9_]+)\}');
final RegExp _lineBreak = RegExp(r'\r\n|\r|\n');
final RegExp _inlineSpace = RegExp(r'[ \t\f\v]+');

final class PublicReport {
  const PublicReport({
    required this.note,
    required this.app,
    required this.appVersion,
    required this.platform,
    this.item,
  });

  final String note;
  final String app;
  final String appVersion;
  final String platform;
  final ReportItem? item;

  PublicReport withNote(String value) => PublicReport(
    note: value,
    app: app,
    appVersion: appVersion,
    platform: platform,
    item: item,
  );
}

String? _capped(String? value, int max) =>
    value == null ? null : truncateCodePoints(value, max);

ReportItem? cappedItem(ReportItem? item) {
  if (item == null) {
    return null;
  }
  return ReportItem(
    kind: _capped(item.kind, SchemaLimits.reportItemKindMaxLength),
    id: _capped(item.id, SchemaLimits.reportItemIdMaxLength),
    title: _capped(item.title, SchemaLimits.reportItemTitleMaxLength),
    extra: item.extra,
  );
}

String fillTemplate(String template, Map<String, String> values) =>
    template.replaceAllMapped(
      _placeholder,
      (match) => values[match.group(1)] ?? match.group(0)!,
    );

String titleFromNote(String note) {
  for (final line in note.split(_lineBreak)) {
    final collapsed = trimAscii(line.replaceAll(_inlineSpace, ' '));
    if (collapsed.isNotEmpty) {
      return _fitTitle(collapsed);
    }
  }
  return IssueTemplate.titleFallback;
}

String _fitTitle(String text) {
  if (codePointCount(text) <= IssueTemplate.titleMaxLength) {
    return text;
  }
  final room =
      IssueTemplate.titleMaxLength - codePointCount(IssueTemplate.ellipsis);
  return trimAsciiEnd(takeCodePoints(text, room)) + IssueTemplate.ellipsis;
}

String? _itemLabel(ReportItem? item) {
  if (item == null) {
    return null;
  }
  final title = item.title;
  if (title != null && title.isNotEmpty) {
    return title;
  }
  final id = item.id;
  if (id != null && id.isNotEmpty) {
    return id;
  }
  return null;
}

String factsLine(PublicReport report) {
  final line = fillTemplate(IssueTemplate.facts, {
    'app': report.app,
    'appVersion': report.appVersion,
    'platform': report.platform,
  });
  final label = _itemLabel(report.item);
  if (label == null) {
    return line;
  }
  return line + fillTemplate(IssueTemplate.factsItem, {'item': label});
}

String issueBody(PublicReport report, String? reference) {
  final values = {'note': trimAscii(report.note), 'facts': factsLine(report)};
  if (reference == null) {
    return fillTemplate(IssueTemplate.bodyWithoutReference, values);
  }
  values['reference'] = fillTemplate(IssueTemplate.reference, {
    'ref': reference,
  });
  return fillTemplate(IssueTemplate.bodyWithReference, values);
}

String githubNewIssueUrl(String repo, PublicReport report, int maxLength) {
  final base = fillTemplate(Protocol.githubNewIssueUrl, {'repo': repo});
  final title = titleFromNote(report.note);
  final note = trimAscii(report.note);

  String urlFor(String titleText, String noteText) {
    final body = issueBody(report.withNote(noteText), null);
    return '$base?${Protocol.githubTitleParam}='
        '${Uri.encodeComponent(titleText)}'
        '&${Protocol.githubBodyParam}=${Uri.encodeComponent(body)}';
  }

  String cut(String text, int count) =>
      trimAsciiEnd(takeCodePoints(text, count)) + IssueTemplate.ellipsis;

  int largestFitting(int limit, bool Function(int count) fits) {
    var low = 0;
    var high = limit;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (fits(middle)) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  final full = urlFor(title, note);
  if (full.length <= maxLength) {
    return full;
  }

  if (urlFor(title, cut(note, 0)).length <= maxLength) {
    final kept = largestFitting(
      codePointCount(note),
      (count) => urlFor(title, cut(note, count)).length <= maxLength,
    );
    return urlFor(title, cut(note, kept));
  }

  final bareNote = cut(note, 0);
  if (urlFor(cut(title, 0), bareNote).length > maxLength) {
    return base;
  }

  final kept = largestFitting(
    codePointCount(title),
    (count) => urlFor(cut(title, count), bareNote).length <= maxLength,
  );
  return urlFor(cut(title, kept), bareNote);
}
