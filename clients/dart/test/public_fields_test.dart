import 'dart:convert';
import 'dart:io';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

final RegExp _heldField = RegExp(
  r'^\s+final\s+[\w<>?]+\s+(\w+);',
  multiLine: true,
);
final RegExp _readField = RegExp(r'\breport\.(\w+)');

String _issueTextSource() => File('lib/src/issue_text.dart').readAsStringSync();

String _publicReportSource() {
  final source = _issueTextSource();
  final start = source.indexOf('final class PublicReport {');
  final end = source.indexOf('\n}\n', start);
  return source.substring(start, end);
}

void main() {
  test('the generated list is the fields the schema marks x-public', () {
    final schema =
        jsonDecode(
              File(
                '../../contract/schema/report.v1.schema.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    final properties = schema['properties']! as Map<String, Object?>;
    final marked = [
      for (final entry in properties.entries)
        if ((entry.value! as Map<String, Object?>)['x-public'] == true)
          entry.key,
    ];
    expect(marked, isNotEmpty);
    expect(reportPublicFields, marked);
  });

  test('PublicReport holds exactly the public fields', () {
    final held = [
      for (final match in _heldField.allMatches(_publicReportSource()))
        match.group(1)!,
    ];
    expect(held.toSet(), reportPublicFields.toSet());
    expect(held.length, reportPublicFields.length);
  });

  test('the public issue text reads only public fields', () {
    final read = {
      for (final match in _readField.allMatches(_issueTextSource()))
        match.group(1)!,
    };
    expect(read, isNotEmpty);
    expect(read.difference({...reportPublicFields, 'withNote'}), isEmpty);
  });

  test('every public field is a field a report can carry', () {
    final carried =
        Report.fromJson({
          'idempotencyKey': 'ak_x',
          'app': 'example-app',
          'appVersion': '1',
          'platform': 'android',
          'kind': 'feedback',
          'reportedAt': '2026-12-08T10:00:00Z',
          'consent': {'diagnostics': false, 'screenshot': false},
          'note': 'n',
          'item': {'id': 'i'},
        }).toJson().keys.toSet();
    expect(carried.containsAll(reportPublicFields), isTrue);
  });
}
