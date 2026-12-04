import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

Map<String, Object?> _minimal() => <String, Object?>{
  'idempotencyKey': 'ak_0123456789abcdefghjkmnpqrs',
  'app': 'example-app',
  'appVersion': '1.0.0',
  'platform': 'android',
  'kind': 'feedback',
  'reportedAt': '2026-12-04T10:00:00Z',
  'consent': <String, Object?>{'diagnostics': false, 'screenshot': false},
};

void main() {
  group('Report', () {
    test('fills in the defaults the schema names', () {
      final report = Report.fromJson(_minimal());
      expect(report.schemaVersion, 1);
      expect(report.automatic, isFalse);
      expect(report.keepPrivate, isFalse);
      expect(report.trustedDevice, isFalse);
      expect(report.note, isNull);
    });

    test('keeps fields it does not know about and writes them back', () {
      final input = _minimal()..['futureField'] = <String, Object?>{'a': 1};
      final report = Report.fromJson(input);
      expect(report.extra, {
        'futureField': {'a': 1},
      });
      expect(report.toJson()['futureField'], {'a': 1});
    });

    test('an unknown platform or entry point reads as other', () {
      final input =
          _minimal()
            ..['platform'] = 'smartfridge'
            ..['entryPoint'] = 'somewhere-new';
      final report = Report.fromJson(input);
      expect(report.platform, ReportPlatform.other);
      expect(report.entryPoint, EntryPoint.other);
    });

    test('an unknown kind is refused rather than guessed', () {
      expect(
        () => Report.fromJson(_minimal()..['kind'] = 'rant'),
        throwsFormatException,
      );
    });

    test('a missing required field is refused and named', () {
      final input = _minimal()..remove('app');
      expect(
        () => Report.fromJson(input),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('"app"'),
          ),
        ),
      );
    });

    test('a field of the wrong type is refused', () {
      expect(
        () => Report.fromJson(_minimal()..['note'] = 5),
        throwsFormatException,
      );
      expect(
        () => Report.fromJson(_minimal()..['automatic'] = 'yes'),
        throwsFormatException,
      );
      expect(
        () => Report.fromJson(_minimal()..['consent'] = 'all'),
        throwsFormatException,
      );
    });

    test('explicit nulls read as absent', () {
      final report = Report.fromJson(_minimal()..['note'] = null);
      expect(report.note, isNull);
    });

    test('a round trip through JSON text changes nothing', () {
      final input =
          _minimal()
            ..['note'] = 'Hello'
            ..['item'] = {'kind': 'k', 'id': 'i', 'title': 't'}
            ..['screenshots'] = [
              {
                'name': 'a.jpg',
                'mimeType': 'image/jpeg',
                'base64': 'AAAA',
                'width': 1,
                'height': 2,
              },
            ];
      final once = Report.fromJson(input).toJson();
      final twice =
          Report.fromJson(
            jsonDecode(jsonEncode(once)) as Map<String, Object?>,
          ).toJson();
      expect(canonicalJson(twice), canonicalJson(once));
    });

    test('the known fields win over unknown ones of the same name', () {
      final report = Report.fromJson(_minimal());
      final json =
          Report(
            idempotencyKey: report.idempotencyKey,
            app: report.app,
            appVersion: report.appVersion,
            platform: report.platform,
            kind: report.kind,
            reportedAt: report.reportedAt,
            consent: report.consent,
            extra: const {'app': 'spoofed'},
          ).toJson();
      expect(json['app'], 'example-app');
    });
  });

  group('enums', () {
    test('every wire value maps back to itself', () {
      for (final value in ReportPlatform.values) {
        expect(ReportPlatform.fromWire(value.wire), value);
      }
      for (final value in ReportKind.values) {
        expect(ReportKind.fromWire(value.wire), value);
      }
      for (final value in EntryPoint.values) {
        expect(EntryPoint.fromWire(value.wire), value);
      }
      for (final value in AttachmentKind.values) {
        expect(AttachmentKind.fromWire(value.wire), value);
      }
      for (final value in ReceiptStatus.values) {
        expect(ReceiptStatus.fromWire(value.wire), value);
      }
    });

    test('the receipt status falls back to unknown', () {
      expect(ReceiptStatus.fromWire('somethingNew'), ReceiptStatus.unknown);
    });
  });

  group('replies', () {
    test('an accepted reply defaults duplicate to false', () {
      expect(AcceptedReply.fromJson({'id': 'r1'}).duplicate, isFalse);
    });

    test('a refusal keeps its optional detail', () {
      final reply = RefusalReply.fromJson({'refused': 'no', 'detail': 'why'});
      expect(reply.detail, 'why');
      expect(reply.toJson(), {'refused': 'no', 'detail': 'why'});
    });
  });

  group('SchemaLimits agree with the schema file', () {
    final schema =
        readContractJson('schema/report.v1.schema.json')!
            as Map<String, Object?>;
    final properties = schema['properties']! as Map<String, Object?>;

    int limit(String field, String keyword) =>
        (properties[field]! as Map<String, Object?>)[keyword]! as int;

    test('note, email, exception and stack trace lengths', () {
      expect(SchemaLimits.reportNoteMaxLength, limit('note', 'maxLength'));
      expect(SchemaLimits.reportEmailMaxLength, limit('email', 'maxLength'));
      expect(
        SchemaLimits.reportExceptionMaxLength,
        limit('exception', 'maxLength'),
      );
      expect(
        SchemaLimits.reportStackTraceMaxLength,
        limit('stackTrace', 'maxLength'),
      );
    });

    test('screenshot count', () {
      expect(
        SchemaLimits.reportScreenshotsMaxItems,
        limit('screenshots', 'maxItems'),
      );
    });

    test('the key pattern', () {
      expect(
        SchemaLimits.reportIdempotencyKeyPattern,
        (properties['idempotencyKey']! as Map<String, Object?>)['pattern'],
      );
    });
  });
}
