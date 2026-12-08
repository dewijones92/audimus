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

const String _reportId = 'report-1';
const String _liveStatus =
    '"status":"live",'
    '"issueUrl":"https://github.com/example-org/example-app/issues/1",'
    '"issueNumber":1';

Future<TransportResponse> fakeSend(TransportRequest request) async {
  final path = request.url.path;
  if (path == Protocol.pathsReports || path == Protocol.pathsAttachments) {
    return const TransportResponse(status: 201, body: '{"id":"$_reportId"}');
  }
  if (path == Protocol.pathsStatusBatch) {
    return const TransportResponse(
      status: 200,
      body: '{"statuses":[{"id":"$_reportId",$_liveStatus}]}',
    );
  }
  return const TransportResponse(status: 200, body: '{$_liveStatus}');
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
    stdout.writeln(client.strings.askOnceDetail);
    stdout.writeln(client.strings.askOnceYes);
    stdout.writeln(client.strings.askOnceNo);
    stdout.write('Type y for yes, or anything else for no: ');
    final answer = stdin.readLineSync()?.trim().toLowerCase();
    final agreed = answer == 'y' || answer == 'yes';
    final choice = agreed ? CrashChoice.always : CrashChoice.never;
    await client.setCrashChoice(choice);
  }

  var sheet = await client.openSheet();
  if (sheet.publicNoticeRequired) {
    stdout.writeln(client.strings.sheetPublicNotice);
  }
  sheet = sheet.withNote('The lesson list is hard to read in the dark.');

  if (sheet.canSend) {
    try {
      final saved = await client.submit(sheet);
      final drained = await client.drain(DrainTrigger.afterSend);
      final after = await client.afterSubmit(saved, drained);
      stdout.writeln(after.message);
      if (after.receiptLine case final line?) {
        stdout.writeln(line);
      }
    } on SaveFailedException catch (error) {
      stdout.writeln(error.message);
    }
  }

  await client.refreshReceipts();
  for (final receipt in await client.receipts()) {
    stdout.writeln(client.receiptText(receipt));
  }
}
