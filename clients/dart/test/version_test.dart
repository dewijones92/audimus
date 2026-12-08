import 'dart:io';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

void main() {
  test('the client id carries the version in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version =
        RegExp(
          r'^version:\s*(\S+)\s*$',
          multiLine: true,
        ).firstMatch(pubspec)!.group(1)!;
    expect(audimusClientId, 'audimus-dart/$version');
  });

  test('the client id fits the limit the contract sets', () {
    expect(
      audimusClientId.length,
      lessThanOrEqualTo(SchemaLimits.reportClientVersionMaxLength),
    );
  });
}
