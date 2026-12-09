import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

final class _Rig {
  _Rig({bool trusted = false, GzipEncoder? gzip, AudimusConfig? config}) {
    this.config = config ?? testConfig(trustedDevice: trusted);
    client = testClient(
      store: store,
      server: server,
      clock: clock,
      config: this.config,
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
      if (key.startsWith(Protocol.storageEntryPrefix))
        key.substring(Protocol.storageEntryPrefix.length),
  ];

  Map<String, Object?> body(String key) =>
      jsonDecode(store.snapshot[Outbox.bodyStoreKey(key)]!)
          as Map<String, Object?>;

  Map<String, Object?> entry(String key) =>
      jsonDecode(store.snapshot[Outbox.entryStoreKey(key)]!)
          as Map<String, Object?>;
}

final class _ReadFailsFor implements AudimusStore {
  _ReadFailsFor(this._inner, this._key);

  final MemoryStore _inner;
  final String _key;

  @override
  Future<String?> read(String key) {
    if (key == _key) {
      throw StateError('read failed');
    }
    return _inner.read(key);
  }

  @override
  Future<void> write(String key, String value) => _inner.write(key, value);

  @override
  Future<void> delete(String key) => _inner.delete(key);

  @override
  Future<List<String>> keysWithPrefix(String prefix) =>
      _inner.keysWithPrefix(prefix);
}

final class _CrashChoiceFlips implements AudimusStore {
  _CrashChoiceFlips(this._inner, {required this.readsBeforeFlip, this.fails});

  final MemoryStore _inner;
  final int readsBeforeFlip;
  final bool? fails;
  int reads = 0;

  @override
  Future<String?> read(String key) {
    if (key == Protocol.storageCrashChoice) {
      reads++;
      if (reads > readsBeforeFlip) {
        if (fails ?? false) {
          throw StateError('read failed');
        }
        return Future<String?>.value(CrashChoice.never.name);
      }
    }
    return _inner.read(key);
  }

  @override
  Future<void> write(String key, String value) => _inner.write(key, value);

  @override
  Future<void> delete(String key) => _inner.delete(key);

  @override
  Future<List<String>> keysWithPrefix(String prefix) =>
      _inner.keysWithPrefix(prefix);
}

final class _RecordsDeletes implements AudimusStore {
  _RecordsDeletes(this._inner);

  final MemoryStore _inner;
  final List<String> deleted = <String>[];

  @override
  Future<String?> read(String key) => _inner.read(key);

  @override
  Future<void> write(String key, String value) => _inner.write(key, value);

  @override
  Future<void> delete(String key) {
    deleted.add(key);
    return _inner.delete(key);
  }

  @override
  Future<List<String>> keysWithPrefix(String prefix) =>
      _inner.keysWithPrefix(prefix);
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
        expect(body['clientVersion'], audimusClientId);
      },
    );

    test('uses the key the sheet was opened with', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet()).withNote('Hello');
      final result = await rig.client.submit(state);
      expect(result.key, state.reportKey);
    });

    test('tapping send twice makes one report', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet()).withNote('Hello');
      final results = await Future.wait([
        rig.client.submit(state),
        rig.client.submit(state),
      ]);
      expect(results[0].key, results[1].key);
      expect(rig.outboxKeys, [state.reportKey]);
      final later = await rig.client.submit(state);
      expect(later.key, state.reportKey);
      expect(rig.outboxKeys, [state.reportKey]);
    });

    test('a sheet that failed to save can be sent again', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet()).withNote('Hello');
      final poisoned = state.attachItem(
        const ReportItem(extra: {'bad': double.nan}),
      );
      await expectLater(
        rig.client.submit(poisoned),
        throwsA(isA<SaveFailedException>()),
      );
      expect(rig.outboxKeys, isEmpty);
      final result = await rig.client.submit(state);
      expect(rig.outboxKeys, [result.key]);
    });

    test('an unwritable value is a failed save, not a crash', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet(
        item: const ReportItem(extra: {'ratio': double.infinity}),
      )).withNote('Hello');
      await expectLater(
        rig.client.submit(state),
        throwsA(
          isA<SaveFailedException>().having(
            (error) => error.cause,
            'cause',
            isA<ArgumentError>(),
          ),
        ),
      );
    });

    test('cuts every long field of the report to its limit', () async {
      final config = AudimusConfig(
        app: 'example-app',
        appVersion: 'v' * 100,
        platform: ReportPlatform.android,
        endpoint: 'https://feedback.example.net',
        githubRepo: 'example-org/example-app',
        build: 'b' * 100,
        osVersion: 'o' * 100,
        installId: 'i' * 100,
      );
      final rig = _Rig(config: config);
      final state = (await rig.client.openSheet()).withNote('Hello');
      final body = rig.body((await rig.client.submit(state)).key);
      expect(
        (body['appVersion']! as String).length,
        SchemaLimits.reportAppVersionMaxLength,
      );
      expect(
        (body['build']! as String).length,
        SchemaLimits.reportBuildMaxLength,
      );
      expect(
        (body['osVersion']! as String).length,
        SchemaLimits.reportOsVersionMaxLength,
      );
      expect(
        (body['installId']! as String).length,
        SchemaLimits.reportInstallIdMaxLength,
      );
    });

    test('cuts a screenshot name and media type to their limits', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hello')
          .withScreenshot(true);
      final result = await rig.client.submit(
        state,
        screenshots: [
          ScreenshotPart(name: 'n' * 300, mimeType: 'm' * 300, base64: 'AAAA'),
        ],
      );
      final shot =
          rig.body(result.attachmentKeys.single)['screenshot']!
              as Map<String, Object?>;
      expect(
        (shot['name']! as String).length,
        SchemaLimits.screenshotPartNameMaxLength,
      );
      expect(
        (shot['mimeType']! as String).length,
        SchemaLimits.screenshotPartMimeTypeMaxLength,
      );
    });

    test('leaves out a screenshot over the byte limit and says so', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hello')
          .withScreenshot(true);
      final result = await rig.client.submit(
        state,
        screenshots: [
          testScreenshot(1, bytes: Protocol.limitsScreenshotMaxBytes + 1),
          testScreenshot(2, bytes: Protocol.limitsScreenshotMaxBytes),
        ],
      );
      expect(result.attachmentKeys, ['${result.key}.s2']);
      expect(result.skipped.single.kind, AttachmentKind.screenshot);
      expect(result.skipped.single.number, 1);
      expect(result.skipped.single.reason, SkipReason.tooLarge);
      expect(rig.outboxKeys, [result.key, '${result.key}.s2']);
    });

    test('leaves out diagnostics over the byte limit and says so', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hello')
          .withDiagnostics(true);
      final result = await rig.client.submit(
        state,
        diagnostics: {'log': 'x' * Protocol.limitsDiagnosticsMaxBytes},
      );
      expect(result.attachmentKeys, isEmpty);
      expect(result.skipped.single.kind, AttachmentKind.diagnostics);
      expect(result.skipped.single.reason, SkipReason.tooLarge);
      expect(rig.outboxKeys, [result.key]);
    });

    test('diagnostics at the byte limit are kept', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hello')
          .withDiagnostics(true);
      const overhead = '{"log":""}'.length;
      final filler = 'x' * (Protocol.limitsDiagnosticsMaxBytes - overhead);
      final result = await rig.client.submit(
        state,
        diagnostics: {'log': filler},
      );
      expect(result.skipped, isEmpty);
      expect(result.attachmentKeys, ['${result.key}.d']);
    });

    test('diagnostics with an unwritable number are not saved', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hello')
          .withDiagnostics(true);
      final result = await rig.client.submit(
        state,
        diagnostics: {'ratio': double.nan},
      );
      expect(result.skipped.single.reason, SkipReason.notSaved);
      expect(rig.outboxKeys, [result.key]);
    });

    test('diagnostics that contain themselves are skipped, not thrown on, and '
        'the note is still saved', () async {
      final rig = _Rig();
      final cyclic = <String, Object?>{'a': 1};
      cyclic['self'] = cyclic;
      final state = (await rig.client.openSheet())
          .withNote('Hello')
          .withDiagnostics(true);
      final result = await rig.client.submit(state, diagnostics: cyclic);
      expect(result.skipped.single.kind, AttachmentKind.diagnostics);
      expect(result.skipped.single.reason, SkipReason.notSaved);
      expect(rig.outboxKeys, [result.key]);
    });

    test('writes doubles in diagnostics the way every client does', () async {
      final rig = _Rig();
      final state = (await rig.client.openSheet())
          .withNote('Hello')
          .withDiagnostics(true);
      final result = await rig.client.submit(
        state,
        diagnostics: {'battery': 0.82, 'load': 100.0, 'peak': 1e21},
      );
      expect(
        rig.store.snapshot[Outbox.bodyStoreKey('${result.key}.d')],
        contains('"battery":0.82,"load":100,"peak":1e+21'),
      );
    });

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
      final stored = rig.store.snapshot[Outbox.bodyStoreKey(result.key)]!;
      expect(canonicalJson(jsonDecode(stored)), stored);
    });

    test('keeps the size of the body beside the entry', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Hi \u{1F389}'),
      );
      final stored = rig.store.snapshot[Outbox.bodyStoreKey(result.key)]!;
      expect(rig.entry(result.key)['bodyBytes'], utf8.encode(stored).length);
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
        expect(body['clientVersion'], audimusClientId);
        expect(body.containsKey('note'), isFalse);
        expect(body['consent'], {'diagnostics': false, 'screenshot': false});
      },
    );

    test('an automatic report always asks to be kept private', () async {
      final rig = _Rig();
      await rig.client.setCrashChoice(CrashChoice.always);
      final key = await rig.client.sendCrashAutomatically(crash);
      expect(rig.body(key!)['keepPrivate'], true);
      expect(rig.entry(key)['automatic'], true);
    });

    test('switching to never drops a waiting automatic report', () async {
      final rig = _Rig();
      await rig.client.setCrashChoice(CrashChoice.always);
      final crashKey = (await rig.client.sendCrashAutomatically(crash))!;
      final mine = await rig.client.submit(
        (await rig.client.openSheet()).withNote('My own note'),
      );
      expect(rig.outboxKeys, unorderedEquals([crashKey, mine.key]));
      await rig.client.setCrashChoice(CrashChoice.never);
      expect(rig.outboxKeys, [mine.key]);
      expect(
        rig.store.snapshot.containsKey(Outbox.bodyStoreKey(crashKey)),
        isFalse,
      );
    });

    test('an unreadable crash choice sends nothing, without a throw', () async {
      final store = MemoryStore();
      final client = testClient(
        store: _ReadFailsFor(store, Protocol.storageCrashChoice),
        server: FakeServer(),
        clock: FakeClock(),
      );
      expect(await client.sendCrashAutomatically(crash), isNull);
      expect(
        store.snapshot.keys.where(
          (key) => key.startsWith(Protocol.storageEntryPrefix),
        ),
        isEmpty,
      );
      expect(
        client.log.lines().any((line) => line.contains('could not be read')),
        isTrue,
      );
    });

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
      final opened = await rig.client.openSheet(crash: crash);
      final state = opened.withNote('${opened.note} I was rotating');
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

    test('a crash sheet is kept private on a device that is not trusted, and '
        'on a trusted one with the tick off', () async {
      final untrusted = _Rig();
      final opened = await untrusted.client.openSheet(crash: crash);
      final first = await untrusted.client.submit(
        opened.withNote('${opened.note} I was rotating'),
      );
      expect(untrusted.body(first.key)['kind'], 'crash');
      expect(untrusted.body(first.key)['keepPrivate'], true);
      expect(untrusted.body(first.key)['trustedDevice'], false);

      final trusted = _Rig(trusted: true);
      final again = await trusted.client.openSheet(crash: crash);
      final second = await trusted.client.submit(
        again.withNote('${again.note} Again').withKeepPrivate(false),
      );
      expect(trusted.body(second.key)['kind'], 'crash');
      expect(trusted.body(second.key)['keepPrivate'], true);
      expect(trusted.body(second.key)['trustedDevice'], true);
    });

    test('an ordinary report on an untrusted device is still public', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Public'),
      );
      expect(rig.body(result.key)['keepPrivate'], false);
    });

    group('a change of mind while a pass is running', () {
      test('stops an automatic report that was already claimed', () async {
        final store = MemoryStore();
        final server = FakeServer();
        final client = testClient(
          store: _CrashChoiceFlips(store, readsBeforeFlip: 2),
          server: server,
          clock: FakeClock(),
        );
        await client.setCrashChoice(CrashChoice.always);
        final key = await client.sendCrashAutomatically(crash);
        expect(key, isNotNull);

        final drained = await client.drain(DrainTrigger.tap);
        expect(server.requests, isEmpty);
        expect(drained.accepted, 0);
        expect(store.snapshot.containsKey(Outbox.entryStoreKey(key!)), isFalse);
        expect(store.snapshot.containsKey(Outbox.bodyStoreKey(key)), isFalse);
        expect(
          client.log.lines().any(
            (line) => line.contains('dropped after it was claimed'),
          ),
          isTrue,
        );
      });

      test('keeps it, unsent and unclaimed, when the choice cannot be read '
          'after the claim', () async {
        final store = MemoryStore();
        final server = FakeServer();
        final client = testClient(
          store: _CrashChoiceFlips(store, readsBeforeFlip: 2, fails: true),
          server: server,
          clock: FakeClock(),
        );
        await client.setCrashChoice(CrashChoice.always);
        final key = await client.sendCrashAutomatically(crash);

        await client.drain(DrainTrigger.tap);
        expect(server.requests, isEmpty);
        expect(store.snapshot.containsKey(Outbox.entryStoreKey(key!)), isTrue);
        expect(await client.withdraw(key), isTrue);
      });

      test('still sends it when the choice is unchanged', () async {
        final store = MemoryStore();
        final server = FakeServer();
        final client = testClient(
          store: _CrashChoiceFlips(store, readsBeforeFlip: 100),
          server: server,
          clock: FakeClock(),
        );
        await client.setCrashChoice(CrashChoice.always);
        final key = await client.sendCrashAutomatically(crash);
        final drained = await client.drain(DrainTrigger.tap);
        expect(drained.accepted, 1);
        expect(server.reports.keys, [key]);
      });
    });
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
      final stored = rig.store.snapshot.entries.where(
        (entry) => entry.key.startsWith(Protocol.storageReceiptPrefix),
      );
      expect(stored, isNotEmpty);
      expect(
        stored.any((entry) => entry.value.contains('javascript')),
        isFalse,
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
        onDisk =
            rig.store.snapshot.containsKey(
              Outbox.entryStoreKey(request.key!),
            ) &&
            rig.store.snapshot.containsKey(Outbox.bodyStoreKey(request.key!));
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

    test('compresses with an encoder that works in the background', () async {
      final rig = _Rig(gzip: (bytes) async => bytes.reversed.toList());
      await rig.client.submit(
        (await rig.client.openSheet()).withNote('Squash me later'),
      );
      await rig.client.drain(DrainTrigger.tap);
      expect(
        rig.server.requests.single.headers[Protocol.headersContentEncoding],
        Protocol.encodingsGzip,
      );
    });

    test('writes the layout marker the first time it is used', () async {
      final rig = _Rig();
      await rig.client.waitingCount();
      expect(
        rig.store.snapshot[Protocol.storageLayoutKey],
        '${Protocol.storageLayoutVersion}',
      );
    });
  });

  group('withdrawing', () {
    test('takes a waiting note and its attachments back', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet())
            .withNote('Changed my mind')
            .withScreenshot(true),
        screenshots: [testScreenshot(1)],
      );
      expect(await rig.client.withdraw(result.key), isTrue);
      expect(rig.outboxKeys, isEmpty);
      expect(
        rig.store.snapshot.keys.where(
          (key) => key.startsWith(Protocol.storageBodyPrefix),
        ),
        isEmpty,
      );
      expect(await rig.client.receipts(), isEmpty);
    });

    test('cannot take back a note the server already has', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Too late'),
      );
      await rig.client.drain(DrainTrigger.tap);
      expect(await rig.client.withdraw(result.key), isFalse);
      expect((await rig.client.receipts()).single.state, ReceiptState.checking);
    });

    test('says no to a key it does not know', () async {
      final rig = _Rig();
      expect(await rig.client.withdraw('ak_nothing'), isFalse);
    });

    test('removes the attachments before the note', () async {
      final store = _RecordsDeletes(MemoryStore());
      final client = testClient(
        store: store,
        server: FakeServer(),
        clock: FakeClock(),
      );
      final result = await client.submit(
        (await client.openSheet())
            .withNote('Changed my mind')
            .withScreenshot(true)
            .withDiagnostics(true),
        screenshots: [testScreenshot(1)],
        diagnostics: {'a': 1},
      );
      store.deleted.clear();

      expect(await client.withdraw(result.key), isTrue);
      final entryDeletes = [
        for (final key in store.deleted)
          if (key.startsWith(Protocol.storageEntryPrefix)) key,
      ];
      expect(entryDeletes.last, Outbox.entryStoreKey(result.key));
      expect(
        entryDeletes.take(entryDeletes.length - 1),
        unorderedEquals([
          Outbox.entryStoreKey('${result.key}.s1'),
          Outbox.entryStoreKey('${result.key}.d'),
        ]),
      );
    });

    Future<({String older, String newer})> twoNotesOneWithAPicture(
      _Rig rig,
    ) async {
      final older = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Older').withScreenshot(true),
        screenshots: [testScreenshot(1)],
      );
      rig.clock.advance(const Duration(seconds: 1));
      final newer = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Newer'),
      );
      return (older: older.key, newer: newer.key);
    }

    test(
      'a note taken back during a pass does not send its attachments',
      () async {
        final rig = _Rig();
        final keys = await twoNotesOneWithAPicture(rig);
        bool? withdrawn;
        rig.server.duringRequest = (_) async {
          withdrawn = await rig.client.withdraw(keys.older);
        };

        await rig.client.drain(DrainTrigger.tap);
        expect(withdrawn, isTrue);
        expect(rig.server.reports.keys, [keys.newer]);
        expect(rig.server.attachments, isEmpty);
        expect(rig.outboxKeys, isEmpty);
      },
    );

    test('an attachment whose note vanished after the pass listed it is '
        'dropped and not sent alone', () async {
      final rig = _Rig();
      final keys = await twoNotesOneWithAPicture(rig);
      rig.server.duringRequest = (_) async {
        await rig.store.delete(Outbox.entryStoreKey(keys.older));
        await rig.store.delete(Outbox.bodyStoreKey(keys.older));
      };

      await rig.client.drain(DrainTrigger.tap);
      expect(rig.server.reports.keys, [keys.newer]);
      expect(rig.server.attachments, isEmpty);
      expect(rig.outboxKeys, isEmpty);
      expect(
        rig.client.log.lines().any(
          (line) => line.contains('was withdrawn and has no receipt'),
        ),
        isTrue,
      );
    });

    test('a delivered note whose receipt is dismissed mid pass still sends '
        'its attachments', () async {
      final rig = _Rig();
      await rig.client.submit(
        (await rig.client.openSheet()).withNote('Oldest'),
      );
      rig.clock.advance(const Duration(seconds: 1));
      await rig.client.submit(
        (await rig.client.openSheet()).withNote('Middle'),
      );
      rig.clock.advance(const Duration(seconds: 1));
      final newest = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Newest').withScreenshot(true),
        screenshots: [testScreenshot(1)],
      );
      var requests = 0;
      rig.server.onRequest = (_) {
        requests++;
        if (requests == 2) {
          rig.server.duringRequest = (_) async {
            await rig.client.dismissReceipt(newest.key);
          };
        }
      };

      await rig.client.drain(DrainTrigger.tap);

      expect(await rig.client.receipts(), hasLength(2));
      expect(rig.server.reports.keys, contains(newest.key));
      expect(rig.server.attachments.keys, ['${newest.key}.s1']);
      expect(rig.outboxKeys, isEmpty);
    });

    test(
      'an attachment whose note was delivered earlier is still sent',
      () async {
        final rig = _Rig();
        final keys = await twoNotesOneWithAPicture(rig);
        rig.server.setScript([
          {
            'respond': {
              'status': 500,
              'headers': <String, Object?>{},
              'body': '',
            },
          },
        ]);
        await rig.client.drain(DrainTrigger.tap);
        await rig.client.drain(DrainTrigger.tap);
        expect(rig.server.reports.keys, containsAll([keys.older, keys.newer]));
        expect(rig.server.attachments.keys, ['${keys.older}.s1']);
      },
    );

    test('is refused while the note is being sent', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('In flight'),
      );
      bool? withdrawn;
      rig.server.duringRequest = (_) async {
        withdrawn = await rig.client.withdraw(result.key);
      };
      final drained = await rig.client.drain(DrainTrigger.tap);
      expect(withdrawn, isFalse);
      expect(drained.accepted, 1);
      expect(rig.server.reports.keys, [result.key]);
    });
  });

  group('dismissing a receipt', () {
    test('removes it from the list for good', () async {
      final rig = _Rig();
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Done with this'),
      );
      await rig.client.drain(DrainTrigger.tap);
      await rig.client.dismissReceipt(result.key);
      expect(await rig.client.receipts(), isEmpty);
    });
  });

  group('changes', () {
    test('announces a save, a withdrawal and a pass', () async {
      final rig = _Rig();
      var announced = 0;
      final subscription = rig.client.changes.listen((_) => announced++);
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Watch me'),
      );
      await Future<void>.delayed(Duration.zero);
      final afterSave = announced;
      expect(afterSave, greaterThan(0));

      await rig.client.drain(DrainTrigger.tap);
      await Future<void>.delayed(Duration.zero);
      final afterDrain = announced;
      expect(afterDrain, greaterThan(afterSave));

      final second = await rig.client.submit(
        (await rig.client.openSheet()).withNote('And me'),
      );
      await rig.client.withdraw(second.key);
      await Future<void>.delayed(Duration.zero);
      expect(announced, greaterThan(afterDrain + 1));
      expect(result.key, isNotEmpty);
      await subscription.cancel();
    });

    test('goes quiet after dispose and does not throw', () async {
      final rig = _Rig();
      await rig.client.dispose();
      await rig.client.submit(
        (await rig.client.openSheet()).withNote('After dispose'),
      );
      expect(await rig.client.waitingCount(), 1);
    });
  });

  group('after sending', () {
    const strings = AudimusStringsEn();

    Future<AfterSubmit> afterSending(_Rig rig, {bool online = true}) async {
      final result = await rig.client.submit(
        (await rig.client.openSheet()).withNote('Hello'),
      );
      rig.server.online = online;
      final drained = await rig.client.drain(DrainTrigger.afterSend);
      return rig.client.afterSubmit(result, drained);
    }

    test('says thank you once the note has gone', () async {
      final after = await afterSending(_Rig());
      expect(after.message, strings.sheetThanks);
      expect(after.receiptLine, strings.receiptChecking);
    });

    test('says it is saved on the device when there is no signal', () async {
      final after = await afterSending(_Rig(), online: false);
      expect(after.message, strings.sheetSavedOffline);
      expect(after.receiptLine, strings.receiptWaiting);
    });

    test(
      'says it is saved and sending when the pass could not finish it',
      () async {
        final rig = _Rig();
        rig.server.setScript([
          {
            'respond': {
              'status': 500,
              'headers': <String, Object?>{},
              'body': '',
            },
          },
        ]);
        final after = await afterSending(rig);
        expect(after.message, strings.sheetSaved);
        expect(after.receiptLine, strings.receiptWaiting);
      },
    );

    test('says sending is not set up when there is nowhere to send', () async {
      final rig = _Rig(config: testConfig(endpoint: ''));
      final after = await afterSending(rig);
      expect(after.message, strings.sheetSavedNotConfigured);
      expect(after.message, isNot(strings.sheetSavedOffline));
    });
  });

  group('refreshing receipts', () {
    Future<_Rig> rigWithSent(int count) async {
      final rig = _Rig();
      for (var index = 0; index < count; index++) {
        await rig.client.submit(
          (await rig.client.openSheet()).withNote('Note $index'),
        );
        rig.clock.advance(const Duration(seconds: 1));
      }
      await rig.client.drain(DrainTrigger.tap);
      return rig;
    }

    test('asks for fifty reports at most in one request', () async {
      final rig = await rigWithSent(3);
      expect(await rig.client.refreshReceipts(), 0);
      expect(rig.server.batchRequests, 1);
      expect(rig.server.statusRequests, 0);
    });

    test(
      'a receipt dismissed during the refresh is not brought back',
      () async {
        final rig = await rigWithSent(2);
        final receipts = await rig.client.receipts();
        for (final receipt in receipts) {
          rig.server.statusReplies[receipt.reportId!] = const TransportResponse(
            status: 200,
            body: '{"status":"live"}',
          );
        }
        final dismissed = receipts.first.key;
        rig.server.duringRequest = (_) async {
          await rig.client.dismissReceipt(dismissed);
        };

        expect(await rig.client.refreshReceipts(), 1);
        final after = await rig.client.receipts();
        expect(after.map((receipt) => receipt.key), isNot(contains(dismissed)));
        expect(after.single.state, ReceiptState.live);
        expect(
          rig.store.snapshot.containsKey(ReceiptBook.storeKey(dismissed)),
          isFalse,
        );
      },
    );

    test('makes no request when nothing is open', () async {
      final rig = _Rig();
      expect(await rig.client.refreshReceipts(), 0);
      expect(rig.server.requests, isEmpty);
    });

    test('makes no request when there is nowhere to send', () async {
      final rig = await rigWithSent(2);
      final before = rig.server.requests.length;
      final insecure = testClient(
        store: rig.store,
        server: rig.server,
        clock: rig.clock,
        config: testConfig(endpoint: 'http://feedback.example.net'),
      );
      expect(await insecure.refreshReceipts(), 0);
      expect(rig.server.requests.length, before);
    });

    test(
      'a reply that is not a batch falls back for that refresh only',
      () async {
        final rig = await rigWithSent(2);
        for (final receipt in await rig.client.receipts()) {
          rig.server.statusReplies[receipt.reportId!] = const TransportResponse(
            status: 200,
            body: '{"status":"live"}',
          );
        }
        rig.server.setScript([
          {
            'respond': {
              'status': 201,
              'headers': <String, Object?>{},
              'body': '{"id":"report-1"}',
            },
          },
        ]);
        expect(await rig.client.refreshReceipts(), 2);
        expect(rig.server.batchRequests, 1);
        expect(rig.server.statusRequests, 2);
        expect(
          (await rig.client.receipts()).map((receipt) => receipt.state),
          everyElement(ReceiptState.live),
        );

        expect(await rig.client.refreshReceipts(), 0);
        expect(rig.server.batchRequests, 2);
        expect(rig.server.statusRequests, 2);
      },
    );

    test('a batch reply that is not JSON falls back too', () async {
      final rig = await rigWithSent(1);
      rig.server.statusReplies[(await rig.client.receipts()).single.reportId!] =
          const TransportResponse(status: 200, body: '{"status":"live"}');
      rig.server.setScript([
        {
          'respond': {
            'status': 200,
            'headers': <String, Object?>{},
            'body': '<html>Sign in</html>',
          },
        },
      ]);
      expect(await rig.client.refreshReceipts(), 1);
      expect(rig.server.statusRequests, 1);
    });

    test(
      'a batch reply that names only some reports leaves the rest',
      () async {
        final rig = await rigWithSent(2);
        final ids = [
          for (final receipt in await rig.client.receipts()) receipt.reportId!,
        ];
        rig.server.setScript([
          {
            'respond': {
              'status': 200,
              'headers': <String, Object?>{},
              'body': '{"statuses":[{"id":"${ids.first}","status":"live"}]}',
            },
          },
        ]);
        expect(await rig.client.refreshReceipts(), 1);
        final states = {
          for (final receipt in await rig.client.receipts())
            receipt.reportId!: receipt.state,
        };
        expect(states[ids.first], ReceiptState.live);
        expect(states[ids.last], ReceiptState.checking);
        expect(rig.server.statusRequests, 0);
      },
    );

    test('stops when the time for a pass has run out', () async {
      final rig = await rigWithSent(3);
      rig.server.batchAvailable = false;
      rig.server.onRequest =
          (_) => rig.clock.advance(const Duration(seconds: 300));
      await rig.client.refreshReceipts();
      expect(rig.server.statusRequests, 1);
      expect(
        rig.client.log.lines().any((line) => line.contains('out of time')),
        isTrue,
      );
    });

    test('a report the server does not know yet is not a failure', () async {
      final rig = await rigWithSent(3);
      rig.server.batchAvailable = false;
      rig.server.setScript([
        {
          'respond': {
            'status': 404,
            'headers': <String, Object?>{},
            'body': '',
          },
          'times': 3,
        },
      ]);
      await rig.client.refreshReceipts();
      expect(rig.server.statusRequests, 3);
    });
  });
}
