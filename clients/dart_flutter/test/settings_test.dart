import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/settings.dart' show AudimusSettingsKeys;
import 'package:audimus_flutter/src/sheet.dart' show AudimusKeys;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;

import 'support/test_world.dart';
import 'support/widget_testing.dart';

const AudimusStringsEn _strings = AudimusStringsEn();

Receipt _receipt(ReceiptState state) =>
    Receipt(key: 'k', state: state, createdAtMs: 0);

Future<void> _mount(
  WidgetTester tester,
  AudimusTestWorld world, {
  Widget supportRow = const SizedBox.shrink(),
}) async {
  useTallSurface(tester);
  await world.runtime.refresh();
  await tester.pumpWidget(
    world.host(
      home:
          (context) => ListView(
            children: [AudimusSettingsSection(supportRow: supportRow)],
          ),
    ),
  );
  await settle(tester);
}

void main() {
  group('audimusStatusLine', () {
    test('says it is sending while a drain runs', () {
      expect(
        audimusStatusLine(_strings, const AudimusStatus(sending: true)),
        _strings.outboxSending,
      );
    });

    test('says how many are waiting', () {
      expect(
        audimusStatusLine(_strings, const AudimusStatus(waiting: 3)),
        _strings.outboxWaitingLong(count: 3),
      );
    });

    test('says sending is not set up when the endpoint is missing', () {
      expect(
        audimusStatusLine(
          _strings,
          const AudimusStatus(waiting: 1),
          endpoint: EndpointStatus.notConfigured,
        ),
        _strings.sheetSavedNotConfigured,
      );
    });

    test('says there is nothing yet with no receipts', () {
      expect(
        audimusStatusLine(_strings, const AudimusStatus()),
        _strings.receiptEmpty,
      );
    });

    test('says all sent once there are receipts', () {
      expect(
        audimusStatusLine(
          _strings,
          AudimusStatus(receipts: [_receipt(ReceiptState.live)]),
        ),
        _strings.outboxAllSent,
      );
    });

    test('sending wins over waiting', () {
      expect(
        audimusStatusLine(
          _strings,
          const AudimusStatus(sending: true, waiting: 2),
        ),
        _strings.outboxSending,
      );
    });
  });

  group('AudimusSettingsSection', () {
    testWidgets('shows the heading, the send row and the status row', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _mount(tester, world);

      expect(find.text(_strings.receiptListTitle), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(AudimusSettingsKeys.send),
          matching: find.text(
            withoutEmoji(_strings.sheetTitle(app: testAppName)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(AudimusSettingsKeys.status),
          matching: find.text(withoutEmoji(_strings.receiptEmpty)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('places the app support row between send and status', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _mount(tester, world, supportRow: const Text('support row'));

      final send = tester.getTopLeft(find.byKey(AudimusSettingsKeys.send)).dy;
      final support = tester.getTopLeft(find.text('support row')).dy;
      final status =
          tester.getTopLeft(find.byKey(AudimusSettingsKeys.status)).dy;
      expect(send, lessThan(support));
      expect(support, lessThan(status));
    });

    testWidgets('the send row opens the sheet from settings', (tester) async {
      final world = AudimusTestWorld();
      await _mount(tester, world);

      await tester.tap(find.byKey(AudimusSettingsKeys.send));
      await settle(tester);
      await tester.enterText(find.byKey(AudimusKeys.note), 'From settings');
      await tester.pump();
      await tester.tap(find.byKey(AudimusKeys.send));
      await settle(tester);

      expect(world.reports.single['entryPoint'], 'settings');
    });

    testWidgets('shows what is waiting', (tester) async {
      final world = AudimusTestWorld(offline: true);
      await world.save('Waiting note');
      await _mount(tester, world);

      expect(
        find.descendant(
          of: find.byKey(AudimusSettingsKeys.status),
          matching: find.text(
            withoutEmoji(_strings.outboxWaitingLong(count: 1)),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping the status row sends what is waiting', (tester) async {
      final world = AudimusTestWorld();
      await world.save('Waiting note');
      await _mount(tester, world);

      await tester.tap(find.byKey(AudimusSettingsKeys.status));
      await settle(tester);

      expect(world.reports, hasLength(1));
      expect(find.byKey(AudimusSettingsKeys.receipts), findsOneWidget);
    });

    testWidgets('the crash switch reflects and changes the choice', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await _mount(tester, world);
      Switch switchOf() => tester.widget<Switch>(
        find.descendant(
          of: find.byKey(AudimusSettingsKeys.crashSwitch),
          matching: find.byType(Switch),
        ),
      );
      expect(switchOf().value, isFalse);
      expect(find.text(_strings.askOnceSettingsOff), findsOneWidget);

      await tester.tap(find.byKey(AudimusSettingsKeys.crashSwitch));
      await settle(tester);

      expect(await world.client.crashChoice(), CrashChoice.always);
      expect(switchOf().value, isTrue);
      expect(find.text(_strings.askOnceSettingsOn), findsOneWidget);

      await tester.tap(find.byKey(AudimusSettingsKeys.crashSwitch));
      await settle(tester);

      expect(await world.client.crashChoice(), CrashChoice.never);
      expect(switchOf().value, isFalse);
    });
  });

  group('receipts list', () {
    Future<void> openList(WidgetTester tester, AudimusTestWorld world) async {
      await _mount(tester, world);
      await tester.tap(find.byKey(AudimusSettingsKeys.status));
      await settle(tester);
    }

    testWidgets('says so when there is nothing yet', (tester) async {
      final world = AudimusTestWorld();
      await openList(tester, world);

      expect(
        find.descendant(
          of: find.byKey(AudimusSettingsKeys.receipts),
          matching: find.text(_strings.receiptEmpty),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows a live report with its title and opens its issue', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await world.save('The lesson list is hard to read');
      await world.runtime.drain(DrainTrigger.tap);
      await openList(tester, world);
      final receipt = (await world.client.receipts()).single;

      expect(find.text('The lesson list is hard to read'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(Key('audimus-receipt-${receipt.key}')),
          matching: find.text(world.client.receiptText(receipt)),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(Key('audimus-receipt-${receipt.key}')));
      await settle(tester);

      expect(world.opened.single.toString(), 'https://example.test/issues/7');
    });

    testWidgets('a receipt with no issue is not tappable', (tester) async {
      final world = AudimusTestWorld(receiptStatus: ReceiptStatus.queued);
      await world.save('Still being checked');
      await world.runtime.drain(DrainTrigger.tap);
      await openList(tester, world);
      final receipt = (await world.client.receipts()).single;

      await tester.tap(find.byKey(Key('audimus-receipt-${receipt.key}')));
      await settle(tester);

      expect(world.opened, isEmpty);
    });

    testWidgets('a refused report shows why and keeps the note', (
      tester,
    ) async {
      final world = AudimusTestWorld()..refuseReports = true;
      await world.save('Something unwelcome');
      await world.runtime.drain(DrainTrigger.tap);
      await openList(tester, world);
      final receipt = (await world.client.receipts()).single;

      expect(
        find.byKey(Key('audimus-receipt-refusal-${receipt.key}')),
        findsOneWidget,
      );
      expect(find.text('That is not something we take'), findsOneWidget);
      expect(
        find.byKey(Key('audimus-receipt-note-${receipt.key}')),
        findsOneWidget,
      );
    });

    testWidgets('shows how many are still waiting', (tester) async {
      final world = AudimusTestWorld(offline: true);
      await world.save('Waiting note');
      await openList(tester, world);

      expect(
        find.descendant(
          of: find.byKey(AudimusSettingsKeys.receipts),
          matching: find.text(_strings.outboxWaiting(count: 1)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('without a way to open links the receipt is plain text', (
      tester,
    ) async {
      final world = AudimusTestWorld(withUrlOpener: false);
      await world.save('A note');
      await world.runtime.drain(DrainTrigger.tap);
      await openList(tester, world);
      final receipt = (await world.client.receipts()).single;

      await tester.tap(find.byKey(Key('audimus-receipt-${receipt.key}')));
      await settle(tester);

      expect(world.opened, isEmpty);
    });
  });
}
