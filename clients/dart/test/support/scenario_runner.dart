import 'dart:convert';
import 'dart:math';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'fake_world.dart';

final Map<String, Object?> _schema =
    readContractJson('conformance/scenario.schema.json')!
        as Map<String, Object?>;

Map<String, Object?> _definition(String name) =>
    (_schema[r'$defs']! as Map<String, Object?>)[name]! as Map<String, Object?>;

Set<String> _propertyKeys(Map<String, Object?> node) =>
    (node['properties']! as Map<String, Object?>).keys.toSet();

Set<String> _definitionKeys(String name) => _propertyKeys(_definition(name));

final Set<String> _scenarioKeys = _propertyKeys(_schema);

final Map<String, Set<String>> _stepKeys = () {
  final keys = <String, Set<String>>{};
  for (final definition
      in (_schema[r'$defs']! as Map<String, Object?>).values) {
    final properties =
        (definition! as Map<String, Object?>)['properties']
            as Map<String, Object?>?;
    final op = properties?['op'] as Map<String, Object?>?;
    if (properties != null && op != null) {
      keys[op['const']! as String] = properties.keys.toSet();
    }
  }
  return keys;
}();

final Set<String> _scriptItemKeys = {
  ..._definitionKeys('AcceptButLoseReply'),
  ..._definitionKeys('Respond'),
  ..._definitionKeys('Throw'),
};

void _requireKnownKeys(
  String where,
  Map<String, Object?> found,
  Set<String> allowed,
) {
  final unknown = [
    for (final key in found.keys)
      if (!allowed.contains(key)) key,
  ];
  if (unknown.isNotEmpty) {
    fail('$where: unknown key(s) ${unknown.join(', ')}');
  }
}

final class ScenarioWorld {
  ScenarioWorld()
    : store = MemoryStore(),
      server = FakeServer(),
      clock = FakeClock(),
      _random = Random(7) {
    client = _build();
  }

  final MemoryStore store;
  final FakeServer server;
  final FakeClock clock;
  final Random _random;
  late AudimusClient client;
  final Map<String, String> labels = <String, String>{};
  final List<String> submitted = <String>[];
  String _endpoint = 'https://feedback.example.net';
  int _unlabelled = 0;

  AudimusClient _build() => testClient(
    store: store,
    server: server,
    clock: clock,
    config: testConfig(endpoint: _endpoint),
    random: _random,
  );

  void restart({String? endpoint}) {
    if (endpoint != null) {
      _endpoint = endpoint;
    }
    client = _build();
  }

  void record(String key, String? label) {
    _unlabelled++;
    labels[key] = label ?? 'n$_unlabelled';
  }

  String keyFor(String label) {
    for (final entry in labels.entries) {
      if (entry.value == label) {
        return entry.key;
      }
    }
    fail('no report is labelled $label');
  }

  String labelFor(String key) {
    final direct = labels[key];
    if (direct != null) {
      return direct;
    }
    for (final entry in labels.entries) {
      if (key.startsWith('${entry.key}.')) {
        return '${entry.value}${key.substring(entry.key.length)}';
      }
    }
    return key;
  }

  List<Map<String, Object?>> outboxEntries() => [
    for (final entry in store.snapshot.entries)
      if (entry.key.startsWith(Protocol.storageEntryPrefix))
        jsonDecode(entry.value) as Map<String, Object?>,
  ];
}

Future<void> runScenario(Map<String, Object?> scenario) async {
  _requireKnownKeys('${scenario['name']}', scenario, _scenarioKeys);
  final world = ScenarioWorld();
  final steps =
      (scenario['steps']! as List<Object?>).cast<Map<String, Object?>>();
  for (var index = 0; index < steps.length; index++) {
    final step = steps[index];
    final where = '${scenario['name']} step ${index + 1} (${step['op']})';
    final allowed =
        _stepKeys[step['op']] ?? (throw TestFailure('$where: unknown op'));
    _requireKnownKeys(where, step, allowed);
    switch (step['op']) {
      case 'submit':
        await _submit(world, step, where);
      case 'advance':
        world.clock.advance(Duration(seconds: step['seconds']! as int));
      case 'network':
        world.server.online = step['online']! as bool;
      case 'server':
        final script =
            (step['script']! as List<Object?>).cast<Map<String, Object?>>();
        _requireKnownScript(where, script);
        world.server.setScript(script);
      case 'drain':
        await _drain(world, step, where);
      case 'restart':
        world.restart(endpoint: step['endpoint'] as String?);
      case 'crashChoice':
        await world.client.setCrashChoice(
          CrashChoice.values.byName(step['choice']! as String),
        );
      case 'crash':
        final key = await world.client.sendCrashAutomatically(
          const CrashInfo(errorType: 'StateError'),
        );
        expect(key, isNotNull, reason: '$where: the crash report was saved');
        world.record(key!, step['label'] as String?);
      case 'withdraw':
        expect(
          await world.client.withdraw(world.keyFor(step['label']! as String)),
          step['withdrawn'],
          reason: '$where: withdrawn',
        );
      case 'status':
        _setStatus(world, step);
      case 'batchEndpoint':
        world.server.batchAvailable = step['available']! as bool;
      case 'refresh':
        await _refresh(world, step, where);
      case 'expect':
        await _expect(world, step, where);
      default:
        fail('$where: unknown op');
    }
  }
}

void _requireKnownScript(String where, List<Map<String, Object?>> script) {
  for (final item in script) {
    _requireKnownKeys('$where script item', item, _scriptItemKeys);
    final respond = item['respond'];
    if (respond != null) {
      _requireKnownKeys(
        '$where script response',
        respond as Map<String, Object?>,
        _definitionKeys('Response'),
      );
    }
  }
}

void _setStatus(ScenarioWorld world, Map<String, Object?> step) {
  final key = world.keyFor(step['label']! as String);
  world.server.statusReplies['r-$key'] = TransportResponse(
    status: 200,
    body: jsonEncode(<String, Object?>{
      'status': step['status'],
      if (step['issueUrl'] != null) 'issueUrl': step['issueUrl'],
      if (step['shippedIn'] != null) 'shippedIn': step['shippedIn'],
    }),
  );
}

Future<SubmitResult> _submitNote(
  ScenarioWorld world, {
  required String note,
  int screenshots = 0,
  int screenshotBytes = 3,
  bool withDiagnostics = false,
  bool doubleTap = false,
}) async {
  final state = (await world.client.openSheet())
      .withNote(note)
      .withScreenshot(screenshots > 0)
      .withDiagnostics(withDiagnostics);
  Future<SubmitResult> send() => world.client.submit(
    state,
    screenshots: [
      for (var i = 1; i <= screenshots; i++)
        testScreenshot(i, bytes: screenshotBytes),
    ],
    diagnostics:
        withDiagnostics
            ? <String, Object?>{
              'log': <Object?>['line'],
            }
            : null,
  );
  if (!doubleTap) {
    return send();
  }
  final results = await Future.wait([send(), send()]);
  expect(results[1].key, results[0].key, reason: 'a double tap is one report');
  return results.first;
}

Future<void> _submit(
  ScenarioWorld world,
  Map<String, Object?> step,
  String where,
) async {
  final result = await _submitNote(
    world,
    note: step['note']! as String,
    screenshots: (step['screenshots'] as int?) ?? 0,
    screenshotBytes: (step['screenshotBytes'] as int?) ?? 3,
    withDiagnostics: step['diagnostics'] == true,
    doubleTap: step['doubleTap'] == true,
  );
  world.record(result.key, step['label'] as String?);
  world.submitted.add(result.key);
  final wantedSkipped = step['expectSkipped'] as List<Object?>?;
  if (wantedSkipped != null) {
    expect(
      [for (final skipped in result.skipped) skipped.reason.name],
      wantedSkipped,
      reason: '$where: expectSkipped',
    );
  }
}

Future<void> _drain(
  ScenarioWorld world,
  Map<String, Object?> step,
  String where,
) async {
  final trigger = DrainTrigger.values.byName(step['trigger']! as String);
  final repeat = (step['repeat'] as int?) ?? 1;
  final during = step['submitDuring'] as Map<String, Object?>?;
  if (during != null) {
    _requireKnownKeys(
      '$where submitDuring',
      during,
      _definitionKeys('SubmitDuring'),
    );
    world.server.duringRequest = (request) async {
      final result = await _submitNote(world, note: during['note']! as String);
      world.record(result.key, during['label'] as String?);
      world.submitted.add(result.key);
      await world.client.drain(DrainTrigger.afterSend);
    };
  }
  late DrainResult result;
  for (var round = 0; round < repeat; round++) {
    result = await world.client.drain(trigger);
  }
  final wanted =
      (step['expect'] as Map<String, Object?>?) ?? <String, Object?>{};
  _requireKnownKeys('$where expect', wanted, _definitionKeys('DrainExpect'));
  if (wanted['stop'] != null) {
    expect(result.stop.name, wanted['stop'], reason: '$where: stop');
  }
  if (wanted['accepted'] != null) {
    expect(result.accepted, wanted['accepted'], reason: '$where: accepted');
  }
  if (wanted['refused'] != null) {
    expect(result.refused, wanted['refused'], reason: '$where: refused');
  }
  if (wanted['retryLater'] != null) {
    expect(
      result.retryLater,
      wanted['retryLater'],
      reason: '$where: retryLater',
    );
  }
  if (wanted['remaining'] != null) {
    expect(result.remaining, wanted['remaining'], reason: '$where: remaining');
  }
}

Future<void> _refresh(
  ScenarioWorld world,
  Map<String, Object?> step,
  String where,
) async {
  final wanted =
      (step['expect'] as Map<String, Object?>?) ?? <String, Object?>{};
  _requireKnownKeys('$where expect', wanted, _definitionKeys('RefreshExpect'));
  final changed = await world.client.refreshReceipts();
  if (wanted['changed'] != null) {
    expect(changed, wanted['changed'], reason: '$where: changed');
  }
}

Future<void> _expect(
  ScenarioWorld world,
  Map<String, Object?> step,
  String where,
) async {
  final outbox = world.outboxEntries();
  if (step['outbox'] != null) {
    expect(outbox.length, step['outbox'], reason: '$where: outbox');
  }
  if (step['serverReports'] != null) {
    expect(
      world.server.reports.length,
      step['serverReports'],
      reason: '$where: serverReports',
    );
  }
  if (step['serverAttachments'] != null) {
    expect(
      world.server.attachments.length,
      step['serverAttachments'],
      reason: '$where: serverAttachments',
    );
  }
  if (step['requests'] != null) {
    expect(
      world.server.requests.length,
      step['requests'],
      reason: '$where: requests',
    );
  }
  if (step['statusRequests'] != null) {
    expect(
      world.server.statusRequests,
      step['statusRequests'],
      reason: '$where: statusRequests',
    );
  }
  if (step['batchRequests'] != null) {
    expect(
      world.server.batchRequests,
      step['batchRequests'],
      reason: '$where: batchRequests',
    );
  }
  if (step['requestOrder'] != null) {
    expect(
      [
        for (final request in world.server.requests)
          if (request.key != null) world.labelFor(request.key!),
      ],
      step['requestOrder'],
      reason: '$where: requestOrder',
    );
  }
  if (step['outboxAttempts'] != null) {
    for (final wanted
        in (step['outboxAttempts']! as List<Object?>)
            .cast<Map<String, Object?>>()) {
      _requireKnownKeys(
        '$where outboxAttempts',
        wanted,
        _definitionKeys('OutboxAttempts'),
      );
      final matching = [
        for (final entry in outbox)
          if (entry['kind'] == wanted['kind']) entry,
      ];
      expect(
        matching.length,
        1,
        reason: '$where: one ${wanted['kind']} entry expected',
      );
      expect(
        matching.single['attempts'],
        wanted['attempts'],
        reason: '$where: attempts',
      );
      expect(
        matching.single['offlineAttempts'],
        wanted['offlineAttempts'],
        reason: '$where: offlineAttempts',
      );
    }
  }
  if (step['receipts'] != null || step['refusedNotes'] != null) {
    final byKey = {
      for (final receipt in await world.client.receipts()) receipt.key: receipt,
    };
    if (step['receipts'] != null) {
      expect(
        [
          for (final key in world.submitted)
            byKey[key]?.state.name ?? 'missing',
        ],
        step['receipts'],
        reason: '$where: receipts',
      );
    }
    if (step['refusedNotes'] != null) {
      for (final wanted
          in (step['refusedNotes']! as List<Object?>)
              .cast<Map<String, Object?>>()) {
        _requireKnownKeys(
          '$where refusedNotes',
          wanted,
          _definitionKeys('RefusedNote'),
        );
      }
      expect(
        [
          for (final key in world.submitted)
            if (byKey[key]?.state == ReceiptState.refused)
              <String, Object?>{
                'note': byKey[key]!.note,
                'reason': byKey[key]!.refusal,
              },
        ],
        step['refusedNotes'],
        reason: '$where: refusedNotes',
      );
    }
  }
}
