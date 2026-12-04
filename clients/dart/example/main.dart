import 'dart:io';
import 'dart:math';

import 'package:audimus/audimus.dart';

Future<String> loadInstallId(AudimusStore store) async {
  const key = 'example-app.installId';
  final saved = await store.read(key);
  if (saved != null) {
    return saved;
  }
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var index = 0; index < 16; index++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  final created = buffer.toString();
  await store.write(key, created);
  return created;
}

Future<TransportResponse> fakeSend(TransportRequest request) async {
  if (request.method == 'POST') {
    return const TransportResponse(status: 201, body: '{"id":"report-1"}');
  }
  return const TransportResponse(status: 200, body: '{"status":"live"}');
}

Future<void> main() async {
  final store = MemoryStore();
  final client = AudimusClient(
    config: AudimusConfig(
      app: 'example-app',
      appVersion: '1.0.0',
      platform: ReportPlatform.android,
      endpoint: 'https://feedback.example.net',
      githubRepo: 'example-org/example-app',
      installId: await loadInstallId(store),
    ),
    store: store,
    send: fakeSend,
  );

  if (await client.shouldAskCrashQuestion()) {
    stdout.writeln(client.strings.askOnceQuestion);
    await client.setCrashChoice(CrashChoice.always);
  }

  var sheet = await client.openSheet();
  if (sheet.publicNoticeRequired) {
    stdout.writeln(client.strings.sheetPublicNotice);
  }
  sheet = sheet.withNote('The lesson list is hard to read in the dark.');

  if (sheet.canSend) {
    await client.submit(sheet);
    await client.drain(DrainTrigger.afterSend);
  }

  await client.refreshReceipts();
  for (final receipt in await client.receipts()) {
    stdout.writeln(client.receiptText(receipt));
  }
}
