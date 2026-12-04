import 'dart:math';

import 'canonical_json.dart';
import 'clock.dart';
import 'config.dart';
import 'crash_consent.dart';
import 'drain.dart';
import 'generated/models.g.dart';
import 'generated/protocol.g.dart';
import 'generated/strings.g.dart';
import 'issue_text.dart';
import 'keys.dart';
import 'log_buffer.dart';
import 'outbox.dart';
import 'receipts.dart';
import 'sheet_memory.dart';
import 'sheet_state.dart';
import 'store.dart';
import 'text.dart';
import 'transport.dart';

final class SubmitResult {
  const SubmitResult({required this.key, required this.attachmentKeys});

  final String key;
  final List<String> attachmentKeys;
}

final class SaveFailedException implements Exception {
  const SaveFailedException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'SaveFailedException: $message';
}

final class AudimusClient {
  AudimusClient({
    required this.config,
    required AudimusStore store,
    required SendFunction send,
    GzipEncoder? gzip,
    Clock? clock,
    Random? random,
    LogBuffer? log,
    this.strings = const AudimusStringsEn(),
  }) : _clock = clock ?? systemClock,
       _keys = IdempotencyKeys(random),
       _memory = DiagnosticsMemory(store),
       _consent = CrashConsent(store),
       log = log ?? LogBuffer(clock ?? systemClock) {
    _outbox = Outbox(store, this.log);
    _receipts = ReceiptBook(store, this.log);
    _transport = Transport(
      endpoint: config.endpoint,
      send: send,
      log: this.log,
      gzip: gzip,
    );
    _drainer = Drainer(
      outbox: _outbox,
      transport: _transport,
      receipts: _receipts,
      log: this.log,
      clock: _clock,
    );
  }

  final AudimusConfig config;
  final AudimusStrings strings;
  final LogBuffer log;

  final Clock _clock;
  final IdempotencyKeys _keys;
  final DiagnosticsMemory _memory;
  final CrashConsent _consent;
  late final Outbox _outbox;
  late final ReceiptBook _receipts;
  late final Transport _transport;
  late final Drainer _drainer;

  Future<SheetState> openSheet({
    EntryPoint? entryPoint,
    ReportItem? item,
    CrashInfo? crash,
  }) async => SheetState.open(
    config,
    entryPoint: entryPoint,
    item: item,
    crash: crash,
    rememberedDiagnostics: await _memory.read(),
    strings: strings,
  );

  Future<SubmitResult> submit(
    SheetState state, {
    List<ScreenshotPart> screenshots = const <ScreenshotPart>[],
    Map<String, Object?>? diagnostics,
  }) async {
    if (!state.canSend) {
      log.add('submit refused: the sheet cannot be sent yet');
      throw StateError('The feedback sheet is not ready to send.');
    }
    final nowMs = _clock().millisecondsSinceEpoch;
    final key = _keys.create();
    final note = state.trimmedNote;
    final email = state.trimmedEmail;
    final crash = state.crash;

    final report = Report(
      idempotencyKey: key,
      app: config.app,
      appVersion: config.appVersion,
      platform: config.platform,
      kind: state.kind,
      reportedAt: formatUtcSeconds(DateTime.fromMillisecondsSinceEpoch(nowMs)),
      consent: ReportConsent(
        diagnostics: state.includeDiagnostics,
        screenshot: state.includeScreenshot,
      ),
      build: config.build,
      osVersion: config.osVersion,
      installId: config.installId,
      entryPoint: state.entryPoint,
      note: note,
      email: email.isEmpty ? null : email,
      item: _cappedItem(state.item),
      exception:
          crash == null
              ? null
              : truncateCodePoints(
                crash.errorType,
                SchemaLimits.reportExceptionMaxLength,
              ),
      stackTrace: _stackTrace(crash),
      keepPrivate: state.keepPrivate,
      trustedDevice: config.trustedDevice,
    );

    await _saveNote(
      OutboxEntry(
        key: key,
        kind: OutboxKind.note,
        path: Protocol.pathsReports,
        body: canonicalJson(report.toJson()),
        createdAtMs: nowMs,
        title: titleFromNote(note),
      ),
    );

    final attachmentKeys = <String>[];
    if (state.includeScreenshot) {
      final wanted =
          screenshots.take(SchemaLimits.reportScreenshotsMaxItems).toList();
      for (var index = 0; index < wanted.length; index++) {
        final attachmentKey = IdempotencyKeys.screenshot(key, index + 1);
        final saved = await _putAttachment(
          parentKey: key,
          key: attachmentKey,
          kind: OutboxKind.screenshot,
          upload: AttachmentUpload(
            idempotencyKey: attachmentKey,
            reportKey: key,
            app: config.app,
            kind: AttachmentKind.screenshot,
            screenshot: wanted[index],
          ),
          createdAtMs: nowMs,
        );
        if (saved) {
          attachmentKeys.add(attachmentKey);
        }
      }
    }
    if (state.includeDiagnostics && diagnostics != null) {
      final attachmentKey = IdempotencyKeys.diagnostics(key);
      final saved = await _putAttachment(
        parentKey: key,
        key: attachmentKey,
        kind: OutboxKind.diagnostics,
        upload: AttachmentUpload(
          idempotencyKey: attachmentKey,
          reportKey: key,
          app: config.app,
          kind: AttachmentKind.diagnostics,
          diagnostics: diagnostics,
        ),
        createdAtMs: nowMs,
      );
      if (saved) {
        attachmentKeys.add(attachmentKey);
      }
    }

    try {
      await _memory.write(state.includeDiagnostics);
    } on Object catch (error) {
      log.add('diagnostics choice not remembered: ${error.runtimeType}');
    }
    log.add(
      'saved report $key with ${attachmentKeys.length} attachment(s) '
      'entry=${state.entryPoint.wire} kind=${state.kind.wire}',
    );
    return SubmitResult(key: key, attachmentKeys: attachmentKeys);
  }

  Future<String?> sendCrashAutomatically(CrashInfo crash) async {
    final choice = await _consent.read();
    if (choice != CrashChoice.always) {
      log.add('automatic crash report not sent: choice=${choice.name}');
      return null;
    }
    final nowMs = _clock().millisecondsSinceEpoch;
    final key = _keys.create();
    final report = Report(
      idempotencyKey: key,
      app: config.app,
      appVersion: config.appVersion,
      platform: config.platform,
      kind: ReportKind.crash,
      reportedAt: formatUtcSeconds(DateTime.fromMillisecondsSinceEpoch(nowMs)),
      consent: const ReportConsent(diagnostics: false, screenshot: false),
      build: config.build,
      osVersion: config.osVersion,
      installId: config.installId,
      automatic: true,
      entryPoint: EntryPoint.crash,
      exception: truncateCodePoints(
        crash.errorType,
        SchemaLimits.reportExceptionMaxLength,
      ),
      stackTrace: _stackTrace(crash),
      trustedDevice: config.trustedDevice,
    );
    try {
      await _saveNote(
        OutboxEntry(
          key: key,
          kind: OutboxKind.note,
          path: Protocol.pathsReports,
          body: canonicalJson(report.toJson()),
          createdAtMs: nowMs,
        ),
      );
    } on SaveFailedException {
      log.add('automatic crash report $key not saved');
      return null;
    }
    log.add('saved automatic crash report $key');
    return key;
  }

  Future<DrainResult> drain(DrainTrigger trigger) => _drainer.run(trigger);

  Future<int> waitingCount() async =>
      (await _outbox.all()).where((entry) => entry.isNote).length;

  Future<List<Receipt>> receipts() async {
    final persisted = await _receipts.load();
    final known = {for (final receipt in persisted) receipt.key};
    final waiting = [
      for (final entry in await _outbox.all())
        if (entry.isNote && !known.contains(entry.key))
          Receipt(
            key: entry.key,
            state: ReceiptState.waiting,
            createdAtMs: entry.createdAtMs,
            title: entry.title,
          ),
    ];
    return [...persisted, ...waiting]..sort(newestReceiptFirst);
  }

  Future<int> refreshReceipts() async {
    var changed = 0;
    for (final receipt in await _receipts.load()) {
      final reportId = receipt.reportId;
      if (!receipt.isOpen || reportId == null) {
        continue;
      }
      final result = await _transport.fetchStatus(reportId);
      switch (result) {
        case StatusFound(:final reply):
          final next = receipt.withStatus(reply);
          await _receipts.upsert(next);
          if (next.state != receipt.state) {
            changed++;
          }
        case StatusUnavailable(:final reason):
          if (reason == NotYetReason.offline ||
              reason == NotYetReason.noAnswer) {
            log.add('receipt refresh stopped: ${reason.name}');
            return changed;
          }
      }
    }
    return changed;
  }

  Future<CrashChoice> crashChoice() => _consent.read();

  Future<bool> shouldAskCrashQuestion() async =>
      await _consent.read() == CrashChoice.unset;

  Future<void> setCrashChoice(CrashChoice choice) {
    log.add('crash choice set to ${choice.name}');
    return _consent.write(choice);
  }

  String receiptText(Receipt receipt) => receiptLine(strings, receipt);

  Future<void> _saveNote(OutboxEntry entry) async {
    try {
      await _outbox.put(entry);
    } on Object catch (error) {
      log.add('save failed for ${entry.key}: ${error.runtimeType}');
      throw SaveFailedException(strings.sheetSaveFailed, cause: error);
    }
  }

  Future<bool> _putAttachment({
    required String parentKey,
    required String key,
    required OutboxKind kind,
    required AttachmentUpload upload,
    required int createdAtMs,
  }) async {
    try {
      await _outbox.put(
        OutboxEntry(
          key: key,
          kind: kind,
          path: Protocol.pathsAttachments,
          body: canonicalJson(upload.toJson()),
          createdAtMs: createdAtMs,
          parentKey: parentKey,
        ),
      );
      return true;
    } on Object catch (error) {
      log.add('attachment $key not saved: ${error.runtimeType}');
      return false;
    }
  }

  ReportItem? _cappedItem(ReportItem? item) {
    if (item == null) {
      return null;
    }
    return ReportItem(
      kind: _capped(item.kind, SchemaLimits.reportItemKindMaxLength),
      id: _capped(item.id, SchemaLimits.reportItemIdMaxLength),
      title: _capped(item.title, SchemaLimits.reportItemTitleMaxLength),
      extra: item.extra,
    );
  }

  String? _capped(String? value, int max) =>
      value == null ? null : truncateCodePoints(value, max);

  String? _stackTrace(CrashInfo? crash) {
    final trace = crash?.stackTrace;
    if (trace == null) {
      return null;
    }
    return truncateCodePoints(trace, SchemaLimits.reportStackTraceMaxLength);
  }
}
