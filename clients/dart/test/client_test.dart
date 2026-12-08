import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

final class _Rig {
  _Rig({bool trusted = false, GzipEncoder? gzip}) {
    config = testConfig(trustedDevice: trusted);
    client = testClient(
      store: store,
      server: server,
      clock: clock,
      config: config,
      gzip: gzip,
    );
  }

  final MemoryStore store = MemoryStore();
  final FakeServer server = FakeServer();
  final FakeClock clock = FakeClock();
  late final AudimusConfig config;
  late final AudimusClient client;

  List<String> get outboxKeys => [
    for (final key in store.snapshot.keys)
      if (key.startsWith(Protocol.storageOutboxPrefix))
        key.substring(Protocol.storageOutboxPrefix.length),
  ];

  Map<String, Object?> body(String key) {
    final entry =
        jsonDecode(store.snapshot['${Protocol.storageOutboxPrefix}$key']!)
            as Map<String, Object?>;
    return jsonDecode(entry['body']! as String) as Map<String, Object?>;
  }
}

void main() {
  group('submit', () {
    test('saves the note before its attachments', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hello')
          .withScreenshot(true)
          .withDiagnostics(true);
      final result = await rig.client.submit(
        state,
        screenshots: [testScreenshot(1)],
        diagnostics: {
          'log': <Object?>['x'],
        },
      );
      expect(rig.outboxKeys, [
        result.key,
        '${result.key}.s1',
        '${result.key}.d',
      ]);
      expect(result.attachmentKeys, ['${result.key}.s1', '${result.key}.d']);
    });

    test('writes the whole report to disk and sends nothing', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet()).withNote('Hello');
      await rig.client.submit(state);
      expect(rig.server.requests, isEmpty);
      expect(await rig.client.waitingCount(), 1);
    });

    test(
      'puts the facts, the entry point and the formatted time in the report',
      () async {
        final rig = _Rig();
        final state = (await rig.client.openSheet(
          entryPoint: EntryPoint.settings,
        )).withNote('  Hello  ').withEmail(' person@example.com ');
        final result = await rig.client.submit(state);
        final body = rig.body(result.key);
        expect(body['app'], 'example-app');
        expect(body['appVersion'], '1.2.3');
        expect(body['platform'], 'android');
        expect(body['build'], '12');
        expect(body['osVersion'], 'Android 15');
        expect(body['installId'], 'inst_test');
        expect(body['kind'], 'feedback');
        expect(body['entryPoint'], 'settings');
        expect(body['note'], 'Hello');
        expect(body['email'], 'person@example.com');
        expect(body['reportedAt'], '2026-12-04T10:00:00Z');
        expect(body['automatic'], false);
        expect(body['keepPrivate'], false);
        expect(body['trustedDevice'], false);
        expect(body['idempotencyKey'], result.key);
      },
    );

    test('leaves the email out when it is blank', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hi')
          .withEmail('  ');
      final result = await rig.client.submit(state);
      expect(rig.body(result.key).containsKey('email'), isFalse);
    });

    test(
      'never puts diagnostics or screenshots inside the report itself',
      () async {
        final rig = _Rig();
        final state = (await rig.client.openSheet())
            .withNote('Hi')
            .withScreenshot(true)
            .withDiagnostics(true);
        final result = await rig.client.submit(
          state,
          screenshots: [testScreenshot(1)],
          diagnostics: {'secret': 'value'},
        );
        final body = rig.body(result.key);
        expect(body.containsKey('screenshots'), isFalse);
        expect(body.containsKey('diagnostics'), isFalse);
        expect((body['consent']! as Map<String, Object?>)['diagnostics'], true);
        expect((body['consent']! as Map<String, Object?>)['screenshot'], true);
      },
    );

    test('attaches the item only when the sheet was opened from it', () async {
      final rig = _Rig();
      final fromItem = await rig.client.submit(
        (await rig.client.openSheet(
          item: const ReportItem(id: 'p-1', title: 'Gran Vals'),
        )).withNote('About this'),
      );
      final fromMenu = await rig.client.submit(
        (await rig.client.openSheet()).withNote('General'),
      );
      expect(
        (rig.body(fromItem.key)['item']! as Map<String, Object?>)['id'],
        'p-1',
      );
      expect(rig.body(fromItem.key)['entryPoint'], 'item');
      expect(rig.body(fromMenu.key).containsKey('item'), isFalse);
    });

    test('leaves the item out once the chip has been removed', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet(
        item: const ReportItem(id: 'p-1'),
      )).removeItem().withNote('Not about it');
      final result = await rig.client.submit(state);
      expect(rig.body(result.key).containsKey('item'), isFalse);
    });

    group('item field limits', () {
      const grin = '\u{1F600}';
      const limits = {
        'kind': SchemaLimits.reportItemKindMaxLength,
        'id': SchemaLimits.reportItemIdMaxLength,
        'title': SchemaLimits.reportItemTitleMaxLength,
      };

      Future<Map<String, Object?>> sentItem(ReportItem item) async {
        final rig = _Rig();
        final result = await rig.client.submit(
          (await rig.client.openSheet(item: item)).withNote('About this'),
        );
        return rig.body(result.key)['item']! as Map<String, Object?>;
      }

      ReportItem itemWith(String field, String value) => switch (field) {
        'kind' => ReportItem(kind: value),
        'id' => ReportItem(id: value),
        _ => ReportItem(title: value),
      };

      for (final MapEntry(key: field, value: max) in limits.entries) {
        test('keeps an item $field of exactly the limit', () async {
          final value = grin * max;
          final sent = await sentItem(itemWith(field, value));
          expect(sent[field], value);
          expect((sent[field]! as String).runes.length, max);
        });

        test('cuts an item $field one code point over the limit', () async {
          final sent = await sentItem(itemWith(field, grin * (max + 1)));
          expect(sent[field], grin * max);
          expect((sent[field]! as String).runes.length, max);
        });
      }

      test('keeps the other fields of the item as they were', () async {
        final sent = await sentItem(
          ReportItem(
            kind: 'lesson',
            id: 'p-1',
            title: 'T' * (SchemaLimits.reportItemTitleMaxLength + 5),
            extra: const {'unit': 3},
          ),
        );
        expect(sent['kind'], 'lesson');
        expect(sent['id'], 'p-1');
        expect(sent['unit'], 3);
        expect(
          (sent['title']! as String).length,
          SchemaLimits.reportItemTitleMaxLength,
        );
      });
    });

    test('adds at most three screenshots', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hi')
          .withScreenshot(true);
      final result = await rig.client.submit(
        state,
        screenshots: [for (var i = 1; i <= 5; i++) testScreenshot(i)],
      );
      expect(
        result.attachmentKeys.length,
        SchemaLimits.reportScreenshotsMaxItems,
      );
    });

    test('sends no screenshot that was not ticked', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet()).withNote('Hi');
      final result = await rig.client.submit(
        state,
        screenshots: [testScreenshot(1)],
        diagnostics: {'a': 1},
      );
      expect(result.attachmentKeys, isEmpty);
    });

    test('ties each attachment to its report by key', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hi')
          .withDiagnostics(true);
      final result = await rig.client.submit(state, diagnostics: {'a': 1});
      final attachment = rig.body('${result.key}.d');
      expect(attachment['reportKey'], result.key);
      expect(attachment['idempotencyKey'], '${result.key}.d');
      expect(attachment['kind'], 'diagnostics');
      expect(attachment['diagnostics'], {'a': 1});
    });

    test('refuses a sheet that cannot be sent', () async {
      final rig = _Rig();
      final state = await rig.client.openSheet();
      await expectLater(rig.client.submit(state), throwsStateError);
      expect(rig.outboxKeys, isEmpty);
    });

    test(
      'records keepPrivate only for a trusted device that ticked it',
      () async {
        final trusted = _Rig(trusted: true);
        final kept = await trusted.client.submit(
          (await trusted.client.openSheet()).withNote('Private'),
        );
        expect(trusted.body(kept.key)['keepPrivate'], true);
        expect(trusted.body(kept.key)['trustedDevice'], true);

        final shared = await trusted.client.submit(
          (await trusted.client.openSheet())
              .withNote('Public')
              .withKeepPrivate(false),
        );
        expect(trusted.body(shared.key)['keepPrivate'], false);
        expect(trusted.body(shared.key)['trustedDevice'], true);
      },
    );

    test('every report gets its own key', () async {
      final rig = _Rig();
      final keys = <String>{};
      for (var index = 0; index < 5; index++) {
        final result = await rig.client.submit(
          (await rig.client.openSheet()).withNote('Note $index'),
        );
        keys.add(result.key);
      }
      expect(keys.length, 5);
    });

    test('the body is canonical so a retry sends identical bytes', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Hi'),
      );
      final entry =
          jsonDecode(
                rig
                    .store
                    .snapshot['${Protocol.storageOutboxPrefix}${result.key}']!,
              )
              as Map<String, Object?>;
      final stored = entry['body']! as String;
      expect(canonicalJson(jsonDecode(stored)), stored);
    });
  });

  group('remembering the diagnostics choice', () {
    test('starts off, then follows the last report sent', () async {
      final rig = _Rig();
      expect((await rig.client.openSheet()).includeDiagnostics, isFalse);

      await rig.client.submit(
        (await rig.client.openSheet()).withNote('One').withDiagnostics(true),
        diagnostics: {'a': 1},
      );
      expect((await rig.client.openSheet()).includeDiagnostics, isTrue);

      await rig.client.submit(
        (await rig.client.openSheet()).withNote('Two').withDiagnostics(false),
      );
      expect((await rig.client.openSheet()).includeDiagnostics, isFalse);
    });

    test('never carries the screenshot tick over', () async {
      final rig = _Rig();
      await rig.client.submit(
        (await rig.client.openSheet()).withNote('One').withScreenshot(true),
        screenshots: [testScreenshot(1)],
      );
      expect((await rig.client.openSheet()).includeScreenshot, isFalse);
    });
  });

  group('crash reports', () {
    const crash = CrashInfo(errorType: 'StateError', stackTrace: '#0 main');

    test('asks the question until it has been answered', () async {
      final rig = _Rig();
      expect(await rig.client.shouldAskCrashQuestion(), isTrue);
      await rig.client.setCrashChoice(CrashChoice.never);
      expect(await rig.client.shouldAskCrashQuestion(), isFalse);
      expect(await rig.client.crashChoice(), CrashChoice.never);
    });

    test('sends nothing without a yes', () async {
      final rig = _Rig();
      expect(await rig.client.sendCrashAutomatically(crash), isNull);
      await rig.client.setCrashChoice(CrashChoice.never);
      expect(await rig.client.sendCrashAutomatically(crash), isNull);
      expect(rig.outboxKeys, isEmpty);
    });

    test(
      'with a yes it saves an automatic report with no words and no consent',
      () async {
        final rig = _Rig();
        await rig.client.setCrashChoice(CrashChoice.always);
        final key = await rig.client.sendCrashAutomatically(crash);
        final body = rig.body(key!);
        expect(body['automatic'], true);
        expect(body['kind'], 'crash');
        expect(body['entryPoint'], 'crash');
        expect(body['exception'], 'StateError');
        expect(body['stackTrace'], '#0 main');
        expect(body.containsKey('note'), isFalse);
        expect(body['consent'], {'diagnostics': false, 'screenshot': false});
      },
    );

    test(
      'cuts an enormous stack trace and a long error name to the limits',
      () async {
        final rig = _Rig();
        await rig.client.setCrashChoice(CrashChoice.always);
        final key = await rig.client.sendCrashAutomatically(
          CrashInfo(errorType: 'E' * 500, stackTrace: 'x' * 200000),
        );
        final body = rig.body(key!);
        expect(
          (body['exception']! as String).length,
          SchemaLimits.reportExceptionMaxLength,
        );
        expect(
          (body['stackTrace']! as String).length,
          SchemaLimits.reportStackTraceMaxLength,
        );
      },
    );

    test('changing the answer later takes effect for the next crash', () async {
      final rig = _Rig();
      await rig.client.setCrashChoice(CrashChoice.always);
      await rig.client.setCrashChoice(CrashChoice.never);
      expect(await rig.client.sendCrashAutomatically(crash), isNull);
    });

    test('a crash sheet carries the stack trace and the error name', () async {
      final rig = _Rig();
      final state = await rig.client.openSheet(crash: crash);
      final result = await rig.client.submit(state);
      final body = rig.body(result.key);
      expect(body['kind'], 'crash');
      expect(body['automatic'], false);
      expect(body['exception'], 'StateError');
      expect(body['stackTrace'], '#0 main');
      expect(body['entryPoint'], 'crash');
    });

    test(
      'an unanswered question is the same as no, until the person answers',
      () async {
        final rig = _Rig();
        expect(await rig.client.crashChoice(), CrashChoice.unset);
        expect(await rig.client.sendCrashAutomatically(crash), isNull);
      },
    );
  });

  group('receipts', () {
    test('a saved note shows as waiting and then as being checked', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Hello there'),
      );
      var receipts = await rig.client.receipts();
      expect(receipts.single.state, ReceiptState.waiting);
      expect(receipts.single.title, 'Hello there');
      expect(
        rig.client.receiptText(receipts.single),
        const AudimusStringsEn().receiptWaiting,
      );

      await rig.client.drain(DrainTrigger.tap);
      receipts = await rig.client.receipts();
      expect(receipts.single.key, result.key);
      expect(receipts.single.state, ReceiptState.checking);
      expect(receipts.single.reportId, 'r-${result.key}');
    });

    test('lists the newest first', () async {
      final rig = _Rig();
      await rig.client.submit((await rig.client.openSheet()).withNote('Older'));
      rig.clock.advance(const Duration(minutes: 1));
      await rig.client.submit((await rig.client.openSheet()).withNote('Newer'));
      await rig.client.drain(DrainTrigger.tap);
      rig.clock.advance(const Duration(minutes: 1));
      await rig.client.submit(
        (await rig.client.openSheet()).withNote('Newest'),
      );
      final titles = (await rig.client.receipts()).map((r) => r.title).toList();
      expect(titles, ['Newest', 'Newer', 'Older']);
    });

    test('drops an unsafe issue link from a refresh', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Please fix'),
      );
      await rig.client.drain(DrainTrigger.tap);
      rig.server.statusReplies['r-${result.key}'] = const TransportResponse(
        status: 200,
        body: '{"status":"live","issueUrl":"javascript:alert(1)"}',
      );
      expect(await rig.client.refreshReceipts(), 1);
      final receipt = (await rig.client.receipts()).single;
      expect(receipt.state, ReceiptState.live);
      expect(receipt.issueUrl, isNull);
      expect(
        rig.store.snapshot[Protocol.storageReceipts],
        isNot(contains('javascript')),
      );
    });

    test(
      'refreshing follows a report from checking to live to shipped',
      () async {
        final rig = _Rig();
        final result = await rig.client.submit(
          (await rig.client.openSheet()).withNote('Please fix'),
        );
        await rig.client.drain(DrainTrigger.tap);
        final id = 'r-${result.key}';

        rig.server.statusReplies[id] = const TransportResponse(
          status: 200,
          body:
              '{"status":"live","issueUrl":"https://github.com/example-org/example-app/issues/9","issueNumber":9}',
        );
        expect(await rig.client.refreshReceipts(), 1);
        var receipt = (await rig.client.receipts()).single;
        expect(receipt.state, ReceiptState.live);
        expect(
          receipt.issueUrl,
          'https://github.com/example-org/example-app/issues/9',
        );
        expect(receipt.issueNumber, 9);
        expect(
          rig.client.receiptText(receipt),
          const AudimusStringsEn().receiptLive,
        );

        rig.server.statusReplies[id] = const TransportResponse(
          status: 200,
          body: '{"status":"shipped","shippedIn":"v1.4.0"}',
        );
        expect(await rig.client.refreshReceipts(), 1);
        receipt = (await rig.client.receipts()).single;
        expect(receipt.state, ReceiptState.shipped);
        expect(receipt.issueNumber, 9);
        expect(
          rig.client.receiptText(receipt),
          const AudimusStringsEn().receiptShipped(version: '1.4.0'),
        );

        final before = rig.server.requests.length;
        expect(await rig.client.refreshReceipts(), 0);
        expect(rig.server.requests.length, before);
      },
    );

    test('refreshing stops at the first network trouble', () async {
      final rig = _Rig();
      for (final note in ['a', 'b', 'c']) {
        await rig.client.submit((await rig.client.openSheet()).withNote(note));
        rig.clock.advance(const Duration(seconds: 1));
      }
      await rig.client.drain(DrainTrigger.tap);
      rig.server.online = false;
      final before = rig.server.requests.length;
      expect(await rig.client.refreshReceipts(), 0);
      expect(rig.server.requests.length, before);
      expect(
        rig.client.log.lines().any(
          (line) => line.contains('receipt refresh stopped'),
        ),
        isTrue,
      );
    });

    test('a refused note stays in the list as refused', () async {
      final rig = _Rig();
      await rig.client.submit((await rig.client.openSheet()).withNote('No'));
      rig.server.setScript([
        {
          'respond': {
            'status': 400,
            'headers': <String, Object?>{},
            'body': '{"refused":"no"}',
          },
        },
      ]);
      await rig.client.drain(DrainTrigger.tap);
      expect((await rig.client.receipts()).single.state, ReceiptState.refused);
      expect(
        rig.client.receiptText((await rig.client.receipts()).single),
        const AudimusStringsEn().receiptRefused,
      );
    });
  });

  group('storage', () {
    test(
      'a new client on the same store sees everything that was saved',
      () async {
        final rig = _Rig();
        final result = await rig.client.submit(
          (await rig.client.openSheet()).withNote('Survives'),
        );
        final reopened = testClient(
          store: rig.store,
          server: rig.server,
          clock: rig.clock,
        );
        expect(await reopened.waitingCount(), 1);
        await reopened.drain(DrainTrigger.launch);
        expect(rig.server.reports.keys, [result.key]);
        expect(await reopened.waitingCount(), 0);
      },
    );

    test('is written before any send is attempted', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Disk first'),
      );
      var onDisk = false;
      rig.server.onRequest = (request) {
        onDisk = rig.store.snapshot.containsKey(
          '${Protocol.storageOutboxPrefix}${request.key}',
        );
      };
      await rig.client.drain(DrainTrigger.tap);
      expect(onDisk, isTrue);
      expect(result.key, isNotEmpty);
    });

    test('compresses when an encoder is supplied', () async {
      final rig = _Rig(gzip: (bytes) => bytes.reversed.toList());
      await rig.client.submit(
        (await rig.client.openSheet()).withNote('Squash me'),
      );
      await rig.client.drain(DrainTrigger.tap);
      expect(
        rig.server.requests.single.headers[Protocol.headersContentEncoding],
        Protocol.encodingsGzip,
      );
    });
  });
}
