import 'dart:convert';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';
import 'support/scenario_runner.dart';
import 'support/vector_support.dart';

Map<String, Object?> _vectorFile(String name) =>
    readContractJson('conformance/must-fail/vectors/$name')!
        as Map<String, Object?>;

List<Map<String, Object?>> _cases(String name) =>
    (_vectorFile(name)['cases']! as List<Object?>).cast<Map<String, Object?>>();

void _scenariosThatMustFail(String folder) {
  final files = contractFiles('conformance/must-fail/$folder');

  test('$folder: the folder is not empty', () {
    expect(files, isNotEmpty);
  });

  for (final file in files) {
    final scenario =
        jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    test('$folder: ${scenario['name']}', () async {
      await expectLater(runScenario(scenario), throwsA(isA<TestFailure>()));
    });
  }
}

void main() {
  group('scenarios that claim something false', () {
    _scenariosThatMustFail('scenarios');
  });

  group('malformed scenarios', () {
    _scenariosThatMustFail('malformed');
  });

  group('vectors that claim something false', () {
    test('every file has cases', () {
      for (final name in [
        'title.json',
        'classification.json',
        'support_link.json',
      ]) {
        expect(_cases(name), isNotEmpty, reason: name);
      }
    });

    for (final vector in _cases('title.json')) {
      test('title: ${vector['name']}', () {
        expect(
          titleFromNote(vector['note']! as String),
          isNot(vector['title']),
        );
      });
    }

    for (final vector in _cases('classification.json')) {
      test('classification: ${vector['name']}', () {
        final outcome = classifyResponse(
          vector['status']! as int,
          vector['body']! as String,
        );
        expect(describeOutcome(outcome), isNot(vector['expect']));
      });
    }

    for (final vector in _cases('support_link.json')) {
      test('support link: ${vector['name']}', () {
        final url = usableSupportUrl(vector['input'] as String?);
        expect({
          'usable': url != null,
          'host': url?.host,
        }, isNot(vector['expect']));
      });
    }
  });
}
