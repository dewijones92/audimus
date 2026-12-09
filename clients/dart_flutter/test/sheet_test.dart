import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/sheet.dart' show AudimusKeys;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;

import 'support/test_world.dart';
import 'support/widget_testing.dart';

const CrashInfo _crash = CrashInfo(
  errorType: 'StateError',
  stackTrace: '#0 a (a.dart:1)',
);

Future<void> _open(
  WidgetTester tester,
  AudimusTestWorld world, {
  EntryPoint entryPoint = EntryPoint.menu,
  ReportItem? item,
  CrashInfo? crash,
}) async {
  useTallSurface(tester);
  await tester.pumpWidget(
    world.host(
      home:
          (context) => TextButton(
            onPressed:
                () => unawaited(
                  showAudimusSheet(
                    context,
                    world.runtime,
                    entryPoint: entryPoint,
                    item: item,
                    crash: crash,
                    presentation: world.presentation,
                  ),
                ),
            child: const Text('open'),
          ),
    ),
  );
  await tester.tap(find.text('open'));
  await settle(tester);
}

AudimusStrings _strings(AudimusTestWorld world) => world.client.strings;

Future<void> _type(WidgetTester tester, Key key, String text) async {
  await tester.enterText(find.byKey(key), text);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await settle(tester);
}

bool _canSend(WidgetTester tester) =>
    tester
        .widget<FilledButton>(
          find.descendant(
            of: find.byKey(AudimusKeys.send),
            matching: find.byType(FilledButton),
          ),
        )
        .onPressed !=
    null;

bool _ticked(WidgetTester tester, Key key) =>
    tester.widget<CheckboxListTile>(find.byKey(key)).value ?? false;

void main() {
  testWidgets('shows the title, the intro and the public notice', (
    tester,
  ) async {
    final world = AudimusTestWorld();
    await _open(tester, world);
    final strings = _strings(world);

    expect(
      find.text(withoutEmoji(strings.sheetTitle(app: testAppName))),
      findsOneWidget,
    );
    expect(find.text(strings.sheetIntro), findsOneWidget);
    expect(find.text(strings.sheetPublicNotice), findsOneWidget);
    expect(find.text(strings.sheetShareSummary), findsOneWidget);
    expect(world.runtime.sheetOpen, isTrue);
  });

  testWidgets('the sheet is marked open only while it is shown', (
    tester,
  ) async {
    final world = AudimusTestWorld();
    await _open(tester, world);
    expect(world.runtime.sheetOpen, isTrue);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await settle(tester);

    expect(find.byKey(AudimusKeys.note), findsNothing);
    expect(world.runtime.sheetOpen, isFalse);
  });

  testWidgets('not now closes the sheet and sends nothing', (tester) async {
    final world = AudimusTestWorld();
    await _open(tester, world);
    await _type(tester, AudimusKeys.note, 'half written');

    await _tap(tester, AudimusKeys.notNow);

    expect(find.byKey(AudimusKeys.note), findsNothing);
    expect(world.requests, isEmpty);
  });

  testWidgets('Send waits for a note', (tester) async {
    final world = AudimusTestWorld();
    await _open(tester, world);
    expect(_canSend(tester), isFalse);

    await _type(tester, AudimusKeys.note, 'something');

    expect(_canSend(tester), isTrue);
  });

  testWidgets('sending saves, delivers and thanks the person', (tester) async {
    final world = AudimusTestWorld();
    await _open(tester, world);
    await _type(tester, AudimusKeys.note, 'The button is hard to see');

    await _tap(tester, AudimusKeys.send);

    expect(world.reports, hasLength(1));
    expect(world.reports.single['note'], 'The button is hard to see');
    expect(world.reports.single['app'], testApp);
    expect(
      find.text(withoutEmoji(_strings(world).sheetThanks)),
      findsOneWidget,
    );
    expect(find.byKey(AudimusKeys.note), findsNothing);
  });

  testWidgets('offline it is saved and the person is told so', (tester) async {
    final world = AudimusTestWorld(offline: true);
    await _open(tester, world);
    await _type(tester, AudimusKeys.note, 'No signal here');

    await _tap(tester, AudimusKeys.send);

    expect(
      find.text(withoutEmoji(_strings(world).sheetSavedOffline)),
      findsOneWidget,
    );
    expect(await world.client.waitingCount(), 1);
  });

  testWidgets('a refused report shows the refusal, not thanks', (tester) async {
    final world = AudimusTestWorld()..refuseReports = true;
    await _open(tester, world);
    await _type(tester, AudimusKeys.note, 'Something unwelcome');

    await _tap(tester, AudimusKeys.send);

    final strings = _strings(world);
    expect(find.text(withoutEmoji(strings.receiptRefused)), findsOneWidget);
    expect(find.text(withoutEmoji(strings.sheetThanks)), findsNothing);
  });

  testWidgets('a failed save shows why and lets the person try again', (
    tester,
  ) async {
    final world = AudimusTestWorld()..failSaves = true;
    await _open(tester, world);
    await _type(tester, AudimusKeys.note, 'Please keep this');

    await _tap(tester, AudimusKeys.send);

    expect(find.byKey(AudimusKeys.saveError), findsOneWidget);
    expect(find.text(_strings(world).sheetSaveFailed), findsOneWidget);
    expect(find.byKey(AudimusKeys.note), findsOneWidget);
    expect(_canSend(tester), isTrue);

    world.failSaves = false;
    await _tap(tester, AudimusKeys.send);

    expect(world.reports, hasLength(1));
    expect(find.byKey(AudimusKeys.saveError), findsNothing);
  });

  testWidgets('a note that is too long is flagged and cannot be sent', (
    tester,
  ) async {
    final world = AudimusTestWorld();
    await _open(tester, world);

    await _type(
      tester,
      AudimusKeys.note,
      'a' * (SchemaLimits.reportNoteMaxLength + 1),
    );

    expect(
      find.text(
        _strings(world).sheetNoteTooLong(max: SchemaLimits.reportNoteMaxLength),
      ),
      findsOneWidget,
    );
    expect(_canSend(tester), isFalse);
  });

  testWidgets('a bad email is flagged once the field loses focus', (
    tester,
  ) async {
    final world = AudimusTestWorld();
    await _open(tester, world);
    await _type(tester, AudimusKeys.note, 'A note');
    await tester.tap(find.byKey(AudimusKeys.email));
    await _type(tester, AudimusKeys.email, 'not-an-email');
    expect(find.text(_strings(world).sheetEmailInvalid), findsNothing);

    await tester.tap(find.byKey(AudimusKeys.note));
    await settle(tester);

    expect(find.text(_strings(world).sheetEmailInvalid), findsOneWidget);
    expect(_canSend(tester), isFalse);
  });

  testWidgets('a valid email is sent with the report', (tester) async {
    final world = AudimusTestWorld();
    await _open(tester, world);
    await _type(tester, AudimusKeys.note, 'A note');
    await _type(tester, AudimusKeys.email, 'person@example.test');

    await _tap(tester, AudimusKeys.send);

    expect(world.reports.single['email'], 'person@example.test');
  });

  group('attachments', () {
    testWidgets('diagnostics are off until ticked and carry the route', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world);
      await _type(tester, AudimusKeys.note, 'A note');
      expect(_ticked(tester, AudimusKeys.tickDiagnostics), isFalse);

      await _tap(tester, AudimusKeys.tickDiagnostics);
      await _tap(tester, AudimusKeys.send);

      final diagnostics =
          world.attachments.single['diagnostics']! as Map<String, Object?>;
      expect(diagnostics['route'], '/home');
      expect(diagnostics['app'], testApp);
    });

    testWidgets('with the tick off no diagnostics are sent', (tester) async {
      final world = AudimusTestWorld();
      await _open(tester, world);
      await _type(tester, AudimusKeys.note, 'A note');

      await _tap(tester, AudimusKeys.send);

      expect(world.attachments, isEmpty);
    });

    testWidgets('the diagnostics choice is remembered for next time', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world);
      await _type(tester, AudimusKeys.note, 'A note');
      await _tap(tester, AudimusKeys.tickDiagnostics);
      await _tap(tester, AudimusKeys.send);
      await _tap(tester, AudimusKeys.close);

      await tester.tap(find.text('open'));
      await settle(tester);

      expect(_ticked(tester, AudimusKeys.tickDiagnostics), isTrue);
    });

    testWidgets('a captured screenshot can be ticked and is sent', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world);
      await _type(tester, AudimusKeys.note, 'A note');
      expect(_ticked(tester, AudimusKeys.tickScreenshot), isFalse);

      await _tap(tester, AudimusKeys.tickScreenshot);
      await _tap(tester, AudimusKeys.send);

      expect(world.attachments.single['kind'], 'screenshot');
    });

    testWidgets('with no screenshot there is nothing to tick', (tester) async {
      final world = AudimusTestWorld(withScreenshot: false);
      await _open(tester, world);

      expect(find.byKey(AudimusKeys.tickScreenshot), findsNothing);
      expect(find.byKey(AudimusKeys.tickDiagnostics), findsOneWidget);
    });

    testWidgets('diagnostics that cannot be built do not stop the report', (
      tester,
    ) async {
      final world = AudimusTestWorld(
        diagnostics: (crash, route) async => throw StateError('broken'),
      );
      await _open(tester, world);
      await _type(tester, AudimusKeys.note, 'A note');
      await _tap(tester, AudimusKeys.tickDiagnostics);

      await _tap(tester, AudimusKeys.send);

      expect(world.reports, hasLength(1));
      expect(world.attachments, isEmpty);
    });
  });

  group('privacy', () {
    testWidgets('there is no keep-private tick on an ordinary device', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world);

      expect(find.byKey(AudimusKeys.tickKeepPrivate), findsNothing);
      expect(find.text(_strings(world).sheetPublicNotice), findsOneWidget);
    });

    testWidgets('a trusted device keeps reports private until unticked', (
      tester,
    ) async {
      final world = AudimusTestWorld(trustedDevice: true);
      await _open(tester, world);
      final strings = _strings(world);

      expect(_ticked(tester, AudimusKeys.tickKeepPrivate), isTrue);
      expect(find.text(strings.sheetPublicNotice), findsNothing);

      await _tap(tester, AudimusKeys.tickKeepPrivate);

      expect(find.text(strings.sheetPublicNotice), findsOneWidget);
    });

    testWidgets('a private note offers no GitHub link', (tester) async {
      final world = AudimusTestWorld(trustedDevice: true);
      await _open(tester, world);
      await _type(tester, AudimusKeys.note, 'A private note');

      expect(find.byKey(AudimusKeys.github), findsNothing);
    });
  });

  group('GitHub link', () {
    testWidgets('appears with a public note and opens the prefilled issue', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world);
      expect(find.byKey(AudimusKeys.github), findsNothing);
      await _type(tester, AudimusKeys.note, 'A public note');

      await _tap(tester, AudimusKeys.github);

      final url = world.opened.single;
      expect(url.host, 'github.com');
      expect(url.path, contains(testGithubRepo));
      expect(url.path, contains('issues/new'));
      expect(url.toString(), contains('A%20public%20note'));
    });

    testWidgets('is left out when the app gave no way to open a link', (
      tester,
    ) async {
      final world = AudimusTestWorld(withUrlOpener: false);
      await _open(tester, world);
      await _type(tester, AudimusKeys.note, 'A public note');

      expect(find.byKey(AudimusKeys.github), findsNothing);
      expect(
        world.client.log.lines().any((l) => l.contains('github link hidden')),
        isTrue,
      );
    });
  });

  group('about an item', () {
    const item = ReportItem(kind: 'lesson', id: '7', title: 'Lesson seven');

    testWidgets('shows what it is about and can drop it', (tester) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.item, item: item);
      expect(
        find.text(_strings(world).sheetItemChip(item: 'Lesson seven')),
        findsOneWidget,
      );

      await _tap(tester, AudimusKeys.removeItem);

      expect(find.byKey(AudimusKeys.itemChip), findsNothing);
    });

    testWidgets('the item travels with the report', (tester) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.item, item: item);
      await _type(tester, AudimusKeys.note, 'This lesson is wrong');

      await _tap(tester, AudimusKeys.send);

      final sent = world.reports.single['item']! as Map<String, Object?>;
      expect(sent['kind'], 'lesson');
      expect(sent['id'], '7');
      expect(sent['title'], 'Lesson seven');
      expect(world.reports.single['entryPoint'], 'item');
    });

    testWidgets('a dropped item is not sent', (tester) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.item, item: item);
      await _tap(tester, AudimusKeys.removeItem);
      await _type(tester, AudimusKeys.note, 'Something general');

      await _tap(tester, AudimusKeys.send);

      expect(world.reports.single.containsKey('item'), isFalse);
    });
  });

  group('after a crash', () {
    testWidgets('has its own heading, intro and no public notice', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.crash, crash: _crash);
      final strings = _strings(world);

      expect(
        find.text(withoutEmoji(strings.crashTitle(app: testAppName))),
        findsOneWidget,
      );
      expect(find.text(strings.crashIntro), findsOneWidget);
      expect(find.text(strings.sheetPublicNotice), findsNothing);
      expect(find.byKey(AudimusKeys.github), findsNothing);
    });

    testWidgets('the note starts filled in and must be edited to send', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.crash, crash: _crash);
      final field = tester.widget<TextField>(find.byKey(AudimusKeys.note));

      expect(field.controller!.text, contains('StateError'));
      expect(_canSend(tester), isFalse);

      await _type(tester, AudimusKeys.note, 'I was opening a lesson');

      expect(_canSend(tester), isTrue);
    });

    testWidgets('the stack goes to diagnostics, never into the sheet', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.crash, crash: _crash);
      expect(find.textContaining('a.dart'), findsNothing);
      await _type(tester, AudimusKeys.note, 'I was opening a lesson');
      await _tap(tester, AudimusKeys.tickDiagnostics);

      await _tap(tester, AudimusKeys.send);

      final diagnostics =
          world.attachments.single['diagnostics']! as Map<String, Object?>;
      expect(diagnostics['crashStack'], _crash.stackTrace);
      expect(world.reports.single['kind'], 'crash');
      expect(world.reports.single.containsKey('stackTrace'), isFalse);
    });

    testWidgets('asks once whether to send crashes automatically', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.crash, crash: _crash);

      expect(find.text(_strings(world).askOnceQuestion), findsOneWidget);
    });

    testWidgets('does not ask again once there is a choice', (tester) async {
      final world = AudimusTestWorld();
      await world.client.setCrashChoice(CrashChoice.never);
      await _open(tester, world, entryPoint: EntryPoint.crash, crash: _crash);

      expect(find.byKey(AudimusKeys.askYes), findsNothing);
    });

    testWidgets('an ordinary feedback sheet never asks', (tester) async {
      final world = AudimusTestWorld();
      await _open(tester, world);

      expect(find.byKey(AudimusKeys.askYes), findsNothing);
    });

    testWidgets('yes saves the choice, sends the crash and locks Send', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.crash, crash: _crash);
      await _type(tester, AudimusKeys.note, 'I was opening a lesson');

      await _tap(tester, AudimusKeys.askYes);

      expect(await world.client.crashChoice(), CrashChoice.always);
      expect(world.reports.single['automatic'], isTrue);
      expect(find.text(_strings(world).askOnceThanksYes), findsOneWidget);
      expect(find.byKey(AudimusKeys.askNo), findsNothing);
      expect(_canSend(tester), isFalse);
    });

    testWidgets('no saves the choice and still lets the person send', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _open(tester, world, entryPoint: EntryPoint.crash, crash: _crash);
      await _type(tester, AudimusKeys.note, 'I was opening a lesson');

      await _tap(tester, AudimusKeys.askNo);

      expect(await world.client.crashChoice(), CrashChoice.never);
      expect(world.requests, isEmpty);
      expect(find.text(_strings(world).askOnceThanksNo), findsOneWidget);
      expect(_canSend(tester), isTrue);
    });

    testWidgets('a sheet that never opens leaves the crash waiting', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      late BuildContext gone;
      await tester.pumpWidget(
        world.host(
          home: (context) {
            gone = context;
            return const SizedBox();
          },
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await world.runtime.handleCrash(_crash);

      await showAudimusSheet(
        gone,
        world.runtime,
        entryPoint: EntryPoint.crash,
        crash: _crash,
        presentation: world.presentation,
      );

      expect(world.runtime.crashPrompt.value, same(_crash));
      expect((await world.pending.read())!.errorType, 'StateError');
      expect(world.runtime.sheetOpen, isFalse);
    });

    testWidgets('closing the sheet clears the waiting crash prompt', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await world.runtime.handleCrash(_crash);
      expect(world.runtime.crashPrompt.value, same(_crash));
      await _open(tester, world, entryPoint: EntryPoint.crash, crash: _crash);

      await _tap(tester, AudimusKeys.notNow);

      expect(world.runtime.crashPrompt.value, isNull);
      expect(await world.pending.read(), isNull);
    });
  });

  testWidgets('uses the strings the client was given', (tester) async {
    final world = AudimusTestWorld();
    await _open(tester, world);

    expect(
      find.text(world.client.strings.sheetNoteLabel),
      findsAtLeastNWidgets(1),
    );
    expect(find.text(world.client.strings.sheetSend), findsOneWidget);
    expect(find.text(world.client.strings.sheetCancel), findsOneWidget);
  });
}
