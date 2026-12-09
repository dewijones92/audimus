import 'package:flutter_test/flutter_test.dart' as flutter_test;

const flutter_test.Timeout widgetTestTimeout = flutter_test.Timeout(
  Duration(seconds: 20),
);

void testWidgets(
  String description,
  flutter_test.WidgetTesterCallback callback,
) {
  flutter_test.testWidgets(description, callback, timeout: widgetTestTimeout);
}
