import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/button.dart'
    show audimusEntryLabel, audimusReportItem, fitAudimusText;
import 'package:audimus_flutter/src/sheet.dart' show AudimusKeys;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;

import 'support/test_world.dart';
import 'support/widget_testing.dart';

Future<void> _send(WidgetTester tester, String note) async {
  await tester.enterText(find.byKey(AudimusKeys.note), note);
  await tester.pump();
  await tester.tap(find.byKey(AudimusKeys.send));
  await settle(tester);
}

void main() {
  group('fitAudimusText', () {
    test('leaves short text alone', () {
      expect(fitAudimusText('short', 10), 'short');
    });

    test('cuts by characters, not by code units', () {
      expect(fitAudimusText('ab😀cd', 3), 'ab😀');
    });

    test('keeps text exactly at the limit', () {
      expect(fitAudimusText('abc', 3), 'abc');
    });
  });

  group('audimusReportItem', () {
    test('keeps a small item as it is', () {
      final item = audimusReportItem(kind: 'lesson', id: '7', title: 'Seven');

      expect(item.kind, 'lesson');
      expect(item.id, '7');
      expect(item.title, 'Seven');
    });

    test('an empty title is left out', () {
      expect(
        audimusReportItem(kind: 'lesson', id: '7', title: '').title,
        isNull,
      );
    });

    test('long values are cut to the schema limits', () {
      final item = audimusReportItem(
        kind: 'k' * 500,
        id: 'i' * 500,
        title: 't' * 500,
      );

      expect(item.kind!.length, SchemaLimits.reportItemKindMaxLength);
      expect(item.id!.length, SchemaLimits.reportItemIdMaxLength);
      expect(item.title!.length, SchemaLimits.reportItemTitleMaxLength);
    });
  });

  testWidgets(
    'audimusEntryLabel is the sheet title split into emoji and text',
    (tester) async {
      final world = AudimusTestWorld();

      final label = audimusEntryLabel(world.runtime);

      final title = world.client.strings.sheetTitle(app: testAppName);
      expect('${label.emoji} ${label.text}', title);
      expect(label.emoji, isNotEmpty);
    },
  );

  group('AudimusButton', () {
    testWidgets('is labelled with the sheet title', (tester) async {
      final world = AudimusTestWorld();

      await tester.pumpWidget(
        world.host(home: (context) => const AudimusButton()),
      );

      expect(
        find.byTooltip(world.client.strings.sheetTitle(app: testAppName)),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsOneWidget);
    });

    testWidgets('tapping it opens the sheet from the menu entry', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      useTallSurface(tester);
      await tester.pumpWidget(
        world.host(home: (context) => const AudimusButton()),
      );

      await tester.tap(find.byKey(AudimusButton.buttonKey));
      await settle(tester);
      await _send(tester, 'From the button');

      expect(world.reports.single['entryPoint'], 'menu');
    });

    testWidgets('with an item it reports about that item', (tester) async {
      final world = AudimusTestWorld();
      useTallSurface(tester);
      const item = ReportItem(kind: 'lesson', id: '7', title: 'Lesson seven');
      await tester.pumpWidget(
        world.host(home: (context) => const AudimusButton(item: item)),
      );

      await tester.tap(find.byKey(AudimusButton.buttonKey));
      await settle(tester);
      await _send(tester, 'About this lesson');

      expect(world.reports.single['entryPoint'], 'item');
      expect(
        (world.reports.single['item']! as Map<String, Object?>)['id'],
        '7',
      );
    });

    testWidgets('takes its icon, colour and size from the app', (tester) async {
      final world = AudimusTestWorld();

      await tester.pumpWidget(
        world.host(
          home:
              (context) => const AudimusButton(
                icon: Icons.bug_report,
                color: Colors.red,
                size: 40,
              ),
        ),
      );

      final icon = tester.widget<Icon>(find.byIcon(Icons.bug_report));
      expect(icon.color, Colors.red);
      expect(icon.size, 40);
    });

    testWidgets('can be given a runtime without a scope', (tester) async {
      final world = AudimusTestWorld();
      useTallSurface(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AudimusButton(runtime: world.runtime)),
        ),
      );

      await tester.tap(find.byKey(AudimusButton.buttonKey));
      await settle(tester);

      expect(find.byKey(AudimusKeys.note), findsOneWidget);
    });
  });

  group('AudimusItemTarget', () {
    testWidgets('a long press opens the sheet about that item', (tester) async {
      final world = AudimusTestWorld();
      useTallSurface(tester);
      await tester.pumpWidget(
        world.host(
          home:
              (context) => const AudimusItemTarget(
                kind: 'lesson',
                id: '7',
                title: 'Lesson seven',
                child: Text('a lesson'),
              ),
        ),
      );

      await tester.longPress(find.text('a lesson'));
      await settle(tester);
      expect(
        find.text(world.client.strings.sheetItemChip(item: 'Lesson seven')),
        findsOneWidget,
      );
      await _send(tester, 'This lesson is wrong');

      final item = world.reports.single['item']! as Map<String, Object?>;
      expect(item['kind'], 'lesson');
      expect(world.reports.single['entryPoint'], 'item');
    });

    testWidgets('forItem takes a ready-made item', (tester) async {
      final world = AudimusTestWorld();
      useTallSurface(tester);
      await tester.pumpWidget(
        world.host(
          home:
              (context) => const AudimusItemTarget.forItem(
                item: ReportItem(kind: 'card', id: '9', title: 'Card nine'),
                child: Text('a card'),
              ),
        ),
      );

      await tester.longPress(find.text('a card'));
      await settle(tester);

      expect(
        find.text(world.client.strings.sheetItemChip(item: 'Card nine')),
        findsOneWidget,
      );
    });

    testWidgets('a normal tap goes through to the child', (tester) async {
      final world = AudimusTestWorld();
      var taps = 0;
      await tester.pumpWidget(
        world.host(
          home:
              (context) => AudimusItemTarget(
                kind: 'lesson',
                id: '7',
                title: 'Lesson seven',
                child: TextButton(
                  onPressed: () => taps++,
                  child: const Text('open it'),
                ),
              ),
        ),
      );

      await tester.tap(find.text('open it'));

      expect(taps, 1);
      expect(find.byKey(AudimusKeys.note), findsNothing);
    });
  });
}
