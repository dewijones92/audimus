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

Widget _app(
  AudimusRuntime? runtime,
  GlobalKey<NavigatorState> navigatorKey, {
  Widget home = const Scaffold(body: Text('the app')),
}) => MaterialApp(
  navigatorKey: navigatorKey,
  builder:
      (context, child) => AudimusShell(
        runtime: runtime,
        navigatorKey: navigatorKey,
        child: child!,
      ),
  home: home,
);

void main() {
  testWidgets('without a runtime it shows only the app', (tester) async {
    final key = GlobalKey<NavigatorState>();

    await tester.pumpWidget(_app(null, key));

    expect(find.text('the app'), findsOneWidget);
    expect(find.byType(AudimusScope), findsNothing);
  });

  testWidgets('provides the scope and the screenshot boundary', (tester) async {
    final world = AudimusTestWorld();
    final key = GlobalKey<NavigatorState>();

    await tester.pumpWidget(_app(world.runtime, key));
    await settle(tester);

    final scope = tester.widget<AudimusScope>(find.byType(AudimusScope));
    expect(scope.runtime, same(world.runtime));
    expect(find.byKey(world.runtime.boundaryKey), findsOneWidget);
    expect(find.text('the app'), findsOneWidget);
  });

  testWidgets('sends what is waiting when the app starts', (tester) async {
    final world = AudimusTestWorld();
    await world.save('Left from last time');
    final key = GlobalKey<NavigatorState>();

    await tester.pumpWidget(_app(world.runtime, key));
    await settle(tester);

    expect(world.reports, hasLength(1));
    expect(world.runtime.status.value.waiting, 0);
  });

  testWidgets('sends again when the app comes back to the front', (
    tester,
  ) async {
    final world = AudimusTestWorld();
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(world.runtime, key));
    await settle(tester);
    world.offline = true;
    await world.save('Written while offline');
    world.offline = false;
    expect(world.reports, isEmpty);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);

    expect(world.reports, hasLength(1));
  });

  testWidgets('going to the background does not send', (tester) async {
    final world = AudimusTestWorld();
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(world.runtime, key));
    await settle(tester);
    await world.save('Waiting');
    final before = world.requests.length;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await settle(tester);

    expect(world.requests.length, before);
  });

  testWidgets('starts and stops the background work with the app', (
    tester,
  ) async {
    var listens = 0;
    var stops = 0;
    final world = AudimusTestWorld(
      listenOnline: (callback) {
        listens++;
        return () => stops++;
      },
    );
    final key = GlobalKey<NavigatorState>();

    await tester.pumpWidget(_app(world.runtime, key));
    await settle(tester);
    expect(listens, 1);
    expect(stops, 0);

    await tester.pumpWidget(const SizedBox());
    await settle(tester);

    expect(stops, 1);
  });

  group('crash prompt', () {
    testWidgets('a crash after launch opens the crash sheet', (tester) async {
      final world = AudimusTestWorld();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(world.runtime, key));
      await settle(tester);
      useTallSurface(tester);

      await world.runtime.handleCrash(_crash);
      await settle(tester);

      expect(find.byKey(AudimusKeys.note), findsOneWidget);
      expect(
        find.text(
          withoutEmoji(world.client.strings.crashTitle(app: testAppName)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a crash left from last time opens it at launch', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      await world.pending.write(_crash);
      await world.runtime.restorePendingCrash();
      useTallSurface(tester);
      final key = GlobalKey<NavigatorState>();

      await tester.pumpWidget(_app(world.runtime, key));
      await settle(tester);

      expect(find.byKey(AudimusKeys.note), findsOneWidget);
    });

    testWidgets('does not open a second sheet over one that is open', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(world.runtime, key));
      await settle(tester);
      useTallSurface(tester);
      world.runtime.sheetOpen = true;

      await world.runtime.handleCrash(_crash);
      await settle(tester);

      expect(find.byKey(AudimusKeys.note), findsNothing);
      expect(world.runtime.crashPrompt.value, same(_crash));
    });

    testWidgets('closing the crash sheet clears the prompt for good', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(world.runtime, key));
      await settle(tester);
      useTallSurface(tester);
      await world.runtime.handleCrash(_crash);
      await settle(tester);

      await tester.tap(find.byKey(AudimusKeys.notNow));
      await settle(tester);

      expect(find.byKey(AudimusKeys.note), findsNothing);
      expect(world.runtime.crashPrompt.value, isNull);
      expect(await world.pending.read(), isNull);
    });

    testWidgets('the sheet shown for a crash is the crash sheet', (
      tester,
    ) async {
      final world = AudimusTestWorld();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(world.runtime, key));
      await settle(tester);
      useTallSurface(tester);
      await world.runtime.handleCrash(_crash);
      await settle(tester);
      await tester.enterText(find.byKey(AudimusKeys.note), 'I was reading');
      await tester.pump();

      await tester.tap(find.byKey(AudimusKeys.send));
      await settle(tester);

      expect(world.reports.single['kind'], 'crash');
      expect(world.reports.single['entryPoint'], 'crash');
    });
  });
}
