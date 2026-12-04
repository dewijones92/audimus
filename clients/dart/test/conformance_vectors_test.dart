import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

Map<String, Object?> _file(String name) =>
    readContractJson('conformance/vectors/$name')! as Map<String, Object?>;

List<Map<String, Object?>> _cases(Object? raw) =>
    (raw! as List<Object?>).cast<Map<String, Object?>>();

PublicReport _public(Map<String, Object?> raw) {
  final item = raw['item'] as Map<String, Object?>?;
  return PublicReport(
    note: raw['note']! as String,
    app: raw['app']! as String,
    appVersion: raw['appVersion']! as String,
    platform: raw['platform']! as String,
    item: item == null ? null : ReportItem.fromJson(item),
  );
}

Map<String, Object?> _describe(SendOutcome outcome) => switch (outcome) {
  Accepted(:final reportId, :final duplicate) => {
    'outcome': 'accepted',
    'reportId': reportId,
    'duplicate': duplicate,
  },
  Refused(:final status, :final reason) => {
    'outcome': 'refused',
    'status': status,
    'reason': reason,
  },
  NotYet(:final reason) => {'outcome': 'notYet', 'reason': reason.name},
};

void main() {
  group('envelope', () {
    final envelope = _file('envelope.json');

    for (final vector in _cases(envelope['reports'])) {
      test('report: ${vector['name']}', () {
        final report = Report.fromJson(
          vector['input']! as Map<String, Object?>,
        );
        expect(canonicalJson(report.toJson()), vector['canonical']);
      });
    }

    for (final vector in _cases(envelope['attachments'])) {
      test('attachment: ${vector['name']}', () {
        final upload = AttachmentUpload.fromJson(
          vector['input']! as Map<String, Object?>,
        );
        expect(canonicalJson(upload.toJson()), vector['canonical']);
      });
    }

    for (final vector in _cases(envelope['requests'])) {
      test('request: ${vector['name']}', () async {
        TransportRequest? seen;
        final transport = Transport(
          endpoint: 'https://feedback.example.net',
          log: LogBuffer(),
          send: (request) async {
            seen = request;
            return const TransportResponse(status: 202, body: '{"id":"r1"}');
          },
        );
        await transport.post(
          path: Protocol.pathsReports,
          body: '{}',
          idempotencyKey: vector['key']! as String,
        );
        expect(seen!.headers, vector['headers']);
        expect(seen!.method, 'POST');
        expect(seen!.url.path, Protocol.pathsReports);
      });
    }
  });

  group('title', () {
    for (final vector in _cases(_file('title.json')['cases'])) {
      test(vector['name']! as String, () {
        expect(titleFromNote(vector['note']! as String), vector['title']);
      });
    }
  });

  group('keys', () {
    final keys = _file('keys.json');

    for (final key in (keys['valid']! as List<Object?>).cast<String>()) {
      test(
        'valid: ${key.length > 40 ? '${key.substring(0, 40)}...' : key}',
        () {
          expect(IdempotencyKeys.isValid(key), isTrue);
        },
      );
    }

    for (final key in (keys['invalid']! as List<Object?>).cast<String>()) {
      test(
        'invalid: ${key.length > 40 ? '${key.substring(0, 40)}...' : key}',
        () {
          expect(IdempotencyKeys.isValid(key), isFalse);
        },
      );
    }

    for (final vector in _cases(keys['derived'])) {
      test('derived: ${vector['name']}', () {
        final parent = vector['parent']! as String;
        final actual =
            vector.containsKey('screenshot')
                ? IdempotencyKeys.screenshot(
                  parent,
                  vector['screenshot']! as int,
                )
                : IdempotencyKeys.diagnostics(parent);
        expect(actual, vector['key']);
      });
    }
  });

  group('issue', () {
    for (final vector in _cases(_file('issue.json')['cases'])) {
      final public = _public(vector['public']! as Map<String, Object?>);
      test('title: ${vector['name']}', () {
        expect(titleFromNote(public.note), vector['title']);
      });
      test('body: ${vector['name']}', () {
        expect(issueBody(public, vector['ref'] as String?), vector['body']);
      });
    }
  });

  group('github url', () {
    for (final vector in _cases(_file('github_url.json')['cases'])) {
      test(vector['name']! as String, () {
        final limit =
            (vector['maxUrlLength'] as int?) ?? Protocol.githubMaxUrlLength;
        final url = githubNewIssueUrl(
          vector['repo']! as String,
          _public(vector['public']! as Map<String, Object?>),
          limit,
        );
        expect(url, vector['url']);
        expect(url.length, lessThanOrEqualTo(limit));
      });
    }
  });

  group('emoji split', () {
    for (final vector in _cases(_file('emoji_split.json')['cases'])) {
      test(vector['name']! as String, () {
        final wanted = vector['expect']! as Map<String, Object?>;
        final split = splitLeadingEmoji(vector['input']! as String);
        expect(split.emoji, wanted['emoji']);
        expect(split.text, wanted['text']);
      });
    }
  });

  group('support link', () {
    for (final vector in _cases(_file('support_link.json')['cases'])) {
      test(vector['name']! as String, () {
        final wanted = vector['expect']! as Map<String, Object?>;
        final url = usableSupportUrl(vector['input'] as String?);
        expect(url != null, wanted['usable']);
        if (url != null) {
          expect(url.scheme, 'https');
          expect(url.host, wanted['host']);
        }
      });
    }
  });

  group('app name', () {
    for (final vector in _cases(_file('app_name.json')['cases'])) {
      test(vector['name']! as String, () {
        final raw = vector['config']! as Map<String, Object?>;
        final config = AudimusConfig(
          app: raw['app']! as String,
          displayName: raw['displayName'] as String?,
          appVersion: '1.2.3',
          platform: ReportPlatform.android,
          endpoint: 'https://feedback.example.net',
          githubRepo: 'example-org/example-app',
        );
        const strings = AudimusStringsEn();
        final errorType = vector['errorType']! as String;
        expect(config.appName, vector['appName']);
        expect(strings.sheetTitle(app: config.appName), vector['sheetTitle']);
        expect(strings.crashTitle(app: config.appName), vector['crashTitle']);
        expect(
          strings.supportLabel(app: config.appName),
          vector['supportLabel'],
        );
        expect(
          strings.tipSupportOpensInBrowser(app: config.appName),
          vector['supportHint'],
        );
        final state = SheetState.open(
          config,
          crash: CrashInfo(errorType: errorType),
        );
        expect(state.note, vector['crashPrefill']);
        expect(state.heading(strings), vector['crashTitle']);
      });
    }
  });

  group('classification', () {
    for (final vector in _cases(_file('classification.json')['cases'])) {
      test(vector['name']! as String, () {
        final outcome = classifyResponse(
          vector['status']! as int,
          vector['body']! as String,
        );
        expect(_describe(outcome), vector['expect']);
      });
    }
  });

  group('budget', () {
    final budget = _file('budget.json');

    for (final vector in _cases(budget['timeouts'])) {
      test('timeout for ${vector['bytes']} bytes', () {
        expect(
          sendTimeout(vector['bytes']! as int).inSeconds,
          vector['seconds'],
        );
      });
    }

    for (final vector in _cases(budget['backoff'])) {
      test('backoff after ${vector['attempts']} attempts', () {
        expect(
          backoffFor(vector['attempts']! as int).inSeconds,
          vector['seconds'],
        );
      });
    }
  });
}
