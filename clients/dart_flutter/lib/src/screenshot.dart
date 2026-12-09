import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:audimus/audimus.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

typedef AudimusScreenshotCapturer =
    Future<ScreenshotPart?> Function(GlobalKey boundary);

const String screenshotMimeType = 'image/png';

const String screenshotName = 'screenshot-1.png';

const double defaultScreenshotMaxPixelRatio = 1.5;

double screenshotPixelRatio(
  double devicePixelRatio, {
  double max = defaultScreenshotMaxPixelRatio,
}) => min(devicePixelRatio, max);

Future<ScreenshotPart?> captureBoundaryScreenshot(
  GlobalKey boundary, {
  LogBuffer? log,
  double maxPixelRatio = defaultScreenshotMaxPixelRatio,
}) async {
  try {
    final context = boundary.currentContext;
    final object = context?.findRenderObject();
    if (context == null || object is! RenderRepaintBoundary) {
      log?.add('screenshot: no repaint boundary to capture');
      return null;
    }
    final ratio = screenshotPixelRatio(
      View.maybeOf(context)?.devicePixelRatio ?? 1,
      max: maxPixelRatio,
    );
    final image = await object.toImage(pixelRatio: ratio);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) {
        log?.add('screenshot: the image had no bytes');
        return null;
      }
      log?.add(
        'screenshot ${image.width}x${image.height} '
        'bytes=${bytes.lengthInBytes}',
      );
      return ScreenshotPart(
        name: screenshotName,
        mimeType: screenshotMimeType,
        base64: base64Encode(bytes.buffer.asUint8List()),
        width: image.width,
        height: image.height,
      );
    } finally {
      image.dispose();
    }
  } on Object catch (error) {
    log?.add('screenshot failed: ${error.runtimeType}');
    return null;
  }
}
