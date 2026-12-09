import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/settings.dart' show AudimusSettingsKeys;
import 'package:audimus_flutter/src/sheet.dart' show AudimusKeys;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;

import 'support/widget_testing.dart';

Widget _bare(Widget child) =>
    MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('there is no scope until an app provides one', (tester) async {
    AudimusScope? found;
    await tester.pumpWidget(
      _bare(
        Builder(
          builder: (context) {
            found = AudimusScope.maybeOf(context);
            return const Text('app');
          },
        ),
      ),
    );

    expect(found, isNull);
    expect(find.text('app'), findsOneWidget);
  });

  testWidgets('the button shows nothing without a runtime', (tester) async {
    await tester.pumpWidget(_bare(const AudimusButton()));

    expect(find.byType(IconButton), findsNothing);
    expect(find.byKey(AudimusButton.buttonKey), findsNothing);
  });

  testWidgets('an item target is just its child without a runtime', (
    tester,
  ) async {
    await tester.pumpWidget(
      _bare(
        const AudimusItemTarget(
          kind: 'lesson',
          id: '7',
          title: 'Lesson seven',
          child: Text('a lesson'),
        ),
      ),
    );

    expect(find.text('a lesson'), findsOneWidget);
    await tester.longPress(find.text('a lesson'));
    await tester.pump();
    expect(find.byKey(AudimusKeys.note), findsNothing);
  });

  testWidgets('the settings section is only the support row without one', (
    tester,
  ) async {
    await tester.pumpWidget(
      _bare(const AudimusSettingsSection(supportRow: Text('support row'))),
    );

    expect(find.text('support row'), findsOneWidget);
    expect(find.byKey(AudimusSettingsKeys.send), findsNothing);
    expect(find.byKey(AudimusSettingsKeys.status), findsNothing);
    expect(find.byKey(AudimusSettingsKeys.crashSwitch), findsNothing);
  });

  testWidgets('the settings section is empty with no support row either', (
    tester,
  ) async {
    await tester.pumpWidget(_bare(const AudimusSettingsSection()));

    expect(find.byKey(AudimusSettingsKeys.send), findsNothing);
  });

  testWidgets('the shell is only the app when there is no runtime', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        builder:
            (context, child) =>
                AudimusShell(runtime: null, navigatorKey: key, child: child!),
        home: const Scaffold(body: Text('the app')),
      ),
    );

    expect(find.text('the app'), findsOneWidget);
    expect(find.byType(AudimusScope), findsNothing);
    expect(find.byType(RepaintBoundary), findsWidgets);
  });

  test(
    'an empty endpoint builds no runtime, so every entry point hides',
    () async {
      final runtime = await createAudimusRuntime(
        const AudimusSetup(
          endpoint: '',
          app: 'example-app',
          appVersion: '1',
          githubRepo: 'example-org/example-app',
        ),
      );

      expect(runtime, isNull);
    },
  );
}
