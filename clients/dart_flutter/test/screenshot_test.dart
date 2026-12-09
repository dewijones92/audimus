import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/screenshot.dart'
    show
        defaultScreenshotMaxPixelRatio,
        screenshotMimeType,
        screenshotName,
        screenshotPixelRatio;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('screenshotPixelRatio', () {
    test('keeps a low ratio as it is', () {
      expect(screenshotPixelRatio(1), 1);
    });

    test('caps a high ratio at the default maximum', () {
      expect(screenshotPixelRatio(3), defaultScreenshotMaxPixelRatio);
    });

    test('caps at a given maximum', () {
      expect(screenshotPixelRatio(3, max: 2), 2);
      expect(screenshotPixelRatio(1.25, max: 2), 1.25);
    });
  });

  group('captureBoundaryScreenshot', () {
    testWidgets('captures a repaint boundary as a png', (tester) async {
      final key = GlobalKey();
      final log = LogBuffer();
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: const ColoredBox(
              color: Colors.teal,
              child: SizedBox(width: 120, height: 80),
            ),
          ),
        ),
      );

      final part = await tester.runAsync(
        () => captureBoundaryScreenshot(key, log: log),
      );

      expect(part, isNotNull);
      expect(part!.name, screenshotName);
      expect(part.mimeType, screenshotMimeType);
      expect(part.width, greaterThan(0));
      expect(part.height, greaterThan(0));
      expect(base64Decode(part.base64).take(4).toList(), [
        0x89,
        0x50,
        0x4e,
        0x47,
      ]);
      expect(log.lines().single, contains('screenshot'));
    });

    testWidgets('a lower maximum ratio gives a smaller image', (tester) async {
      final key = GlobalKey();
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(key: key, child: const SizedBox(width: 100)),
        ),
      );

      final small = await tester.runAsync(
        () => captureBoundaryScreenshot(key, maxPixelRatio: 1),
      );
      final large = await tester.runAsync(
        () => captureBoundaryScreenshot(key, maxPixelRatio: 2),
      );

      expect(small!.width, lessThan(large!.width!));
    });

    testWidgets('a key that is not mounted gives nothing and logs it', (
      tester,
    ) async {
      final log = LogBuffer();

      final part = await captureBoundaryScreenshot(GlobalKey(), log: log);

      expect(part, isNull);
      expect(log.lines().single, contains('no repaint boundary'));
    });

    testWidgets('a widget that is not a boundary gives nothing', (
      tester,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(home: SizedBox(key: key, width: 10, height: 10)),
      );

      expect(await captureBoundaryScreenshot(key), isNull);
    });
  });
}
