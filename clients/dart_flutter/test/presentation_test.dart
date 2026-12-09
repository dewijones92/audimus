import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/presentation.dart'
    show
        audimusToneColour,
        buildAudimusButton,
        buildAudimusCard,
        buildAudimusHeader;
import 'package:audimus_flutter/src/settings.dart' show AudimusSettingsKeys;
import 'package:audimus_flutter/src/sheet.dart' show AudimusKeys;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;

import 'support/test_world.dart';
import 'support/widget_testing.dart';

const CrashInfo _crash = CrashInfo(errorType: 'StateError');

class _Calls {
  final List<String> sheets = <String>[];
  final List<AudimusTone> headerTones = <AudimusTone>[];
  final List<AudimusTone> cardTones = <AudimusTone>[];
  final Map<String, AudimusTone> buttonTones = <String, AudimusTone>{};
}

AudimusPresentation _custom(_Calls calls) => AudimusPresentation(
  sheet: (context, builder) {
    calls.sheets.add('sheet');
    return showDialog<void>(
      context: context,
      builder:
          (dialog) =>
              Dialog(child: SingleChildScrollView(child: builder(dialog))),
    );
  },
  header: (context, {required emoji, required title, required tone, subtitle}) {
    calls.headerTones.add(tone);
    return Text('H:$title');
  },
  card: (context, {required child, required tone, onTap}) {
    calls.cardTones.add(tone);
    return Container(
      key: const Key('custom-card'),
      child: GestureDetector(onTap: onTap, child: child),
    );
  },
  button: (context, {required label, required tone, onPressed}) {
    calls.buttonTones[label] = tone;
    return ElevatedButton(onPressed: onPressed, child: Text('B:$label'));
  },
  row:
      (context, {required emoji, required label, onTap}) =>
          ListTile(title: Text('R:$label'), onTap: onTap),
);

Future<void> _open(
  WidgetTester tester,
  AudimusTestWorld world, {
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

void main() {
  testWidgets('the sheet uses the app presenter and builders', (tester) async {
    final calls = _Calls();
    final world = AudimusTestWorld(presentation: _custom(calls));
    await _open(tester, world);
    final strings = world.client.strings;

    expect(calls.sheets, ['sheet']);
    expect(find.byType(Dialog), findsOneWidget);
    expect(
      find.text('H:${withoutEmoji(strings.sheetTitle(app: testAppName))}'),
      findsOneWidget,
    );
    expect(find.text('B:${strings.sheetSend}'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('the app builders are told the tone of each piece', (
    tester,
  ) async {
    final calls = _Calls();
    final world = AudimusTestWorld(presentation: _custom(calls));
    await _open(tester, world, crash: _crash);
    final strings = world.client.strings;

    expect(calls.headerTones, contains(AudimusTone.caution));
    expect(calls.cardTones, contains(AudimusTone.caution));
    expect(calls.buttonTones[strings.sheetSend], AudimusTone.primary);
    expect(calls.buttonTones[strings.askOnceYes], AudimusTone.primary);
    expect(calls.buttonTones[strings.askOnceNo], AudimusTone.neutral);
  });

  testWidgets('a custom send button still sends', (tester) async {
    final calls = _Calls();
    final world = AudimusTestWorld(presentation: _custom(calls));
    await _open(tester, world);
    await tester.enterText(find.byKey(AudimusKeys.note), 'Custom look');
    await tester.pump();

    await tester.tap(find.text('B:${world.client.strings.sheetSend}'));
    await settle(tester);

    expect(world.reports, hasLength(1));
  });

  testWidgets('the settings rows and receipts use the app builders', (
    tester,
  ) async {
    final calls = _Calls();
    final world = AudimusTestWorld(presentation: _custom(calls));
    await world.save('A note');
    await world.runtime.drain(DrainTrigger.tap);
    await world.runtime.refresh();
    useTallSurface(tester);

    await tester.pumpWidget(
      world.host(
        home: (context) => ListView(children: const [AudimusSettingsSection()]),
      ),
    );
    await settle(tester);
    final strings = world.client.strings;

    expect(
      find.text('R:${withoutEmoji(strings.sheetTitle(app: testAppName))}'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('custom-card')), findsOneWidget);

    await tester.tap(find.byKey(AudimusSettingsKeys.status));
    await settle(tester);

    expect(calls.sheets, ['sheet']);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byKey(const Key('custom-card')), findsAtLeastNWidgets(2));
  });

  testWidgets('a button uses the presentation from the scope', (tester) async {
    final calls = _Calls();
    final world = AudimusTestWorld(presentation: _custom(calls));
    useTallSurface(tester);
    await tester.pumpWidget(
      world.host(home: (context) => const AudimusButton()),
    );

    await tester.tap(find.byKey(AudimusButton.buttonKey));
    await settle(tester);

    expect(calls.sheets, ['sheet']);
  });

  testWidgets('an explicit presentation wins over the scope', (tester) async {
    final scopeCalls = _Calls();
    final explicitCalls = _Calls();
    final world = AudimusTestWorld(presentation: _custom(scopeCalls));
    useTallSurface(tester);
    await tester.pumpWidget(
      world.host(
        home: (context) => AudimusButton(presentation: _custom(explicitCalls)),
      ),
    );

    await tester.tap(find.byKey(AudimusButton.buttonKey));
    await settle(tester);

    expect(explicitCalls.sheets, ['sheet']);
    expect(scopeCalls.sheets, isEmpty);
  });

  testWidgets('the default presentation is a modal bottom sheet', (
    tester,
  ) async {
    final world = AudimusTestWorld();
    await _open(tester, world);

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(FilledButton), findsWidgets);
  });

  group('audimusToneColour', () {
    testWidgets('each tone maps to a different container colour', (
      tester,
    ) async {
      final colours = <AudimusTone, Color>{};
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: const ColorScheme.light(
              primaryContainer: Color(0xFF111111),
              tertiaryContainer: Color(0xFF222222),
              surfaceContainerHighest: Color(0xFF333333),
            ),
          ),
          home: Builder(
            builder: (context) {
              for (final tone in AudimusTone.values) {
                colours[tone] = audimusToneColour(context, tone);
              }
              return const SizedBox();
            },
          ),
        ),
      );

      expect(colours[AudimusTone.primary], const Color(0xFF111111));
      expect(colours[AudimusTone.caution], const Color(0xFF222222));
      expect(colours[AudimusTone.neutral], const Color(0xFF333333));
    });
  });

  group('default builders', () {
    testWidgets('the neutral button is outlined, the others filled', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => Column(
                  children: [
                    buildAudimusButton(
                      context,
                      label: 'primary',
                      tone: AudimusTone.primary,
                      onPressed: () {},
                    ),
                    buildAudimusButton(
                      context,
                      label: 'caution',
                      tone: AudimusTone.caution,
                      onPressed: () {},
                    ),
                    buildAudimusButton(
                      context,
                      label: 'neutral',
                      tone: AudimusTone.neutral,
                      onPressed: () {},
                    ),
                  ],
                ),
          ),
        ),
      );

      expect(find.byType(FilledButton), findsNWidgets(2));
      expect(find.byType(OutlinedButton), findsOneWidget);
    });

    testWidgets('the header omits the avatar when there is no emoji', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => buildAudimusHeader(
                  context,
                  emoji: '',
                  title: 'A title',
                  tone: AudimusTone.primary,
                  subtitle: 'A subtitle',
                ),
          ),
        ),
      );

      expect(find.byType(CircleAvatar), findsNothing);
      expect(find.text('A title'), findsOneWidget);
      expect(find.text('A subtitle'), findsOneWidget);
    });

    testWidgets('the card is tappable only when given a handler', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => Column(
                  children: [
                    buildAudimusCard(
                      context,
                      tone: AudimusTone.neutral,
                      child: const Text('plain'),
                    ),
                    buildAudimusCard(
                      context,
                      tone: AudimusTone.neutral,
                      onTap: () => taps++,
                      child: const Text('tappable'),
                    ),
                  ],
                ),
          ),
        ),
      );

      expect(find.byType(InkWell), findsOneWidget);
      await tester.tap(find.text('tappable'));
      expect(taps, 1);
    });
  });
}
