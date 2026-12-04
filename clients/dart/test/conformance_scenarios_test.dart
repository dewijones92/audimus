import 'dart:convert';

import 'package:test/test.dart';

import 'support/fake_world.dart';
import 'support/scenario_runner.dart';

void main() {
  final files = contractFiles('conformance/scenarios');

  test('the scenario folder is not empty', () {
    expect(files.length, greaterThanOrEqualTo(15));
  });

  for (final file in files) {
    final scenario =
        jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    test(scenario['name']! as String, () => runScenario(scenario));
  }
}
