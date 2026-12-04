import 'dart:convert';
import 'dart:math';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'fake_world.dart';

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
  int _unlabelled = 0;

  AudimusClient _build() =>
      testClient(store: store, server: server, clock: clock, random: _random);

  void restart() {
    client = _build();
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
      if (entry.key.startsWith(Protocol.storageOutboxPrefix))
        jsonDecode(entry.value) as Map<String, Object?>,
  ];
}

Future<void> runScenario(Map<String, Object?> scenario) async {
  final world = ScenarioWorld();
  final steps =
      (scenario['steps']! as List<Object?>).cast<Map<String, Object?>>();
  for (var index = 0; index < steps.length; index++) {
    final step = steps[index];
    final where = '${scenario['name']} step ${index + 1} (${step['op']})';
    switch (step['op']) {
      case 'submit':
        await _submit(world, step);
      case 'advance':
        world.clock.advance(Duration(seconds: step['seconds']! as int));
      case 'network':
        world.server.online = step['online']! as bool;
      case 'server':
        world.server.setScript(step['script']! as List<Object?>);
      case 'drain':
        await _drain(world, step, where);
      case 'restart':
        world.restart();
      case 'expect':
        await _expect(world, step, where);
      default:
        fail('$where: unknown op');
    }
  }
}

Future<void> _submit(ScenarioWorld world, Map<String, Object?> step) async {
  final screenshots = (step['screenshots'] as int?) ?? 0;
  final withDiagnostics = step['diagnostics'] == true;
  final state = (await world.client.openSheet())
      .withNote(step['note']! as String)
      .withScreenshot(screenshots > 0)
      .withDiagnostics(withDiagnostics);
  final result = await world.client.submit(
    state,
    screenshots: [for (var i = 1; i <= screenshots; i++) testScreenshot(i)],
    diagnostics:
        withDiagnostics
            ? <String, Object?>{
              'log': <Object?>['line'],
            }
            : null,
  );
  world._unlabelled++;
  world.labels[result.key] =
      (step['label'] as String?) ?? 'n${world._unlabelled}';
  world.submitted.add(result.key);
}

Future<void> _drain(
  ScenarioWorld world,
  Map<String, Object?> step,
  String where,
) async {
  final trigger = DrainTrigger.values.byName(step['trigger']! as String);
  final repeat = (step['repeat'] as int?) ?? 1;
  late DrainResult result;
  for (var round = 0; round < repeat; round++) {
    result = await world.client.drain(trigger);
  }
  final wanted =
      (step['expect'] as Map<String, Object?>?) ?? <String, Object?>{};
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
  if (step['requestOrder'] != null) {
    expect(
      [
        for (final request in world.server.requests)
          world.labelFor(request.key ?? ''),
      ],
      step['requestOrder'],
      reason: '$where: requestOrder',
    );
  }
  if (step['outboxAttempts'] != null) {
    for (final wanted
        in (step['outboxAttempts']! as List<Object?>)
            .cast<Map<String, Object?>>()) {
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
  if (step['receipts'] != null) {
    final byKey = {
      for (final receipt in await world.client.receipts()) receipt.key: receipt,
    };
    expect(
      [for (final key in world.submitted) byKey[key]?.state.name ?? 'missing'],
      step['receipts'],
      reason: '$where: receipts',
    );
  }
}
