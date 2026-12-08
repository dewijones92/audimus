import 'dart:async';
import 'dart:math';

import 'canonical_json.dart';
import 'clock.dart';
import 'config.dart';
import 'crash_consent.dart';
import 'drain.dart';
import 'endpoint.dart';
import 'generated/models.g.dart';
import 'generated/protocol.g.dart';
import 'generated/strings.g.dart';
import 'generated/version.g.dart';
import 'issue_text.dart';
import 'keys.dart';
import 'log_buffer.dart';
import 'outbox.dart';
import 'receipts.dart';
import 'sheet_memory.dart';
import 'sheet_state.dart';
import 'storage_layout.dart';
import 'store.dart';
import 'text.dart';
import 'transport.dart';

enum SkipReason { tooLarge, notSaved }

final class SkippedAttachment {
  const SkippedAttachment({
    required this.kind,
    required this.reason,
    this.number,
  });

  final AttachmentKind kind;
  final SkipReason reason;
  final int? number;
}

final class SubmitResult {
  const SubmitResult({
    required this.key,
    required this.attachmentKeys,
    this.skipped = const <SkippedAttachment>[],
  });

  final String key;
  final List<String> attachmentKeys;
  final List<SkippedAttachment> skipped;
}

final class AfterSubmit {
  const AfterSubmit({required this.message, this.receiptLine});

  final String message;
  final String? receiptLine;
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
    _migration = StorageMigration(store, this.log);
    _outbox = Outbox(store, this.log);
    _receipts = ReceiptBook(store, this.log);
    _transport = Transport(
      endpoint: trimAscii(config.endpoint),
      send: send,
      log: this.log,
      gzip: gzip,
    );
    _drainer = Drainer(
      outbox: _outbox,
      transport: _transport,
      receipts: _receipts,
      consent: _consent,
      endpoint: () => config.endpointStatus,
      log: this.log,
      clock: _clock,
      onChange: _announceChange,
    );
  }

  final AudimusConfig config;
  final AudimusStrings strings;
  final LogBuffer log;

  final Clock _clock;
  final IdempotencyKeys _keys;
  final DiagnosticsMemory _memory;
  final CrashConsent _consent;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final Map<String, Future<SubmitResult>> _submits =
      <String, Future<SubmitResult>>{};
  late final StorageMigration _migration;
  late final Outbox _outbox;
  late final ReceiptBook _receipts;
  late final Transport _transport;
  late final Drainer _drainer;
  Future<void>? _layoutReady;
  bool _batchUnsupported = false;

  Stream<void> get changes => _changes.stream;

  EndpointStatus get endpointStatus => config.endpointStatus;

  Future<void> dispose() => _changes.close();

  Future<SheetState> openSheet({
    EntryPoint? entryPoint,
    ReportItem? item,
    CrashInfo? crash,
  }) async => SheetState.open(
    config,
    reportKey: _keys.create(),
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
    final key = state.reportKey;
    final earlier = _submits[key];
    if (earlier != null) {
      log.add('submit repeated for $key: the first one is returned');
      return earlier;
    }
    final saving = _save(state, screenshots, diagnostics);
    _submits[key] = saving;
    try {
      return await saving;
    } on Object {
      _submits.removeWhere((submitted, _) => submitted == key);
      rethrow;
    }
  }

  Future<SubmitResult> _save(
    SheetState state,
    List<ScreenshotPart> screenshots,
    Map<String, Object?>? diagnostics,
  ) async {
    await _ensureLayout();
    final key = state.reportKey;
    if (await _outbox.exists(key) || await _receipts.find(key) != null) {
      log.add('submit for $key was already saved: nothing more to do');
      return SubmitResult(key: key, attachmentKeys: const <String>[]);
    }
    final nowMs = _clock().millisecondsSinceEpoch;
    final note = state.trimmedNote;
    final email = state.trimmedEmail;
    final crash = state.crash;

    final report = Report(
      idempotencyKey: key,
      app: config.app,
      appVersion: _appVersion,
      platform: config.platform,
      kind: state.kind,
      reportedAt: formatUtcSeconds(DateTime.fromMillisecondsSinceEpoch(nowMs)),
      consent: ReportConsent(
        diagnostics: state.includeDiagnostics,
        screenshot: state.includeScreenshot,
      ),
      build: _build,
      osVersion: _osVersion,
      installId: _installId,
      clientVersion: _clientVersion,
      entryPoint: state.entryPoint,
      note: note,
      email: email.isEmpty ? null : email,
      item: cappedItem(state.item),
      exception: _exception(crash),
      stackTrace: _stackTrace(crash),
      keepPrivate: state.isPrivate,
      trustedDevice: config.trustedDevice,
    );

    await _saveNote(
      key: key,
      report: report,
      createdAtMs: nowMs,
      title: titleFromNote(note),
      automatic: false,
    );

    final attachmentKeys = <String>[];
    final skipped = <SkippedAttachment>[];
    if (state.includeScreenshot) {
      final wanted =
          screenshots.take(SchemaLimits.reportScreenshotsMaxItems).toList();
      if (screenshots.length > wanted.length) {
        log.add(
          'report $key: ${screenshots.length - wanted.length} screenshot(s) '
          'beyond the limit of ${wanted.length} were left out',
        );
      }
      for (var index = 0; index < wanted.length; index++) {
        final number = index + 1;
        final attachmentKey = IdempotencyKeys.screenshot(key, number);
        final part = _cappedScreenshot(wanted[index]);
        final reason =
            decodedBase64Length(part.base64) > Protocol.limitsScreenshotMaxBytes
                ? SkipReason.tooLarge
                : await _putAttachment(
                  parentKey: key,
                  key: attachmentKey,
                  kind: OutboxKind.screenshot,
                  upload: AttachmentUpload(
                    idempotencyKey: attachmentKey,
                    reportKey: key,
                    app: config.app,
                    kind: AttachmentKind.screenshot,
                    screenshot: part,
                  ),
                  createdAtMs: nowMs,
                );
        if (reason == null) {
          attachmentKeys.add(attachmentKey);
        } else {
          log.add('screenshot $number of report $key left out: ${reason.name}');
          skipped.add(
            SkippedAttachment(
              kind: AttachmentKind.screenshot,
              reason: reason,
              number: number,
            ),
          );
        }
      }
    }
    if (state.includeDiagnostics && diagnostics != null) {
      final attachmentKey = IdempotencyKeys.diagnostics(key);
      final reason = await _diagnosticsReason(
        diagnostics,
        parentKey: key,
        key: attachmentKey,
        createdAtMs: nowMs,
      );
      if (reason == null) {
        attachmentKeys.add(attachmentKey);
      } else {
        log.add('diagnostics of report $key left out: ${reason.name}');
        skipped.add(
          SkippedAttachment(kind: AttachmentKind.diagnostics, reason: reason),
        );
      }
    }

    try {
      await _memory.write(state.includeDiagnostics);
    } on Object catch (error) {
      log.add('diagnostics choice not remembered: ${error.runtimeType}');
    }
    log.add(
      'saved report $key with ${attachmentKeys.length} attachment(s) '
      'skipped=${skipped.length} '
      'entry=${state.entryPoint.wire} kind=${state.kind.wire}',
    );
    _announceChange();
    return SubmitResult(
      key: key,
      attachmentKeys: attachmentKeys,
      skipped: skipped,
    );
  }

  Future<String?> sendCrashAutomatically(CrashInfo crash) async {
    final CrashChoice choice;
    try {
      choice = await _consent.read();
    } on Object catch (error) {
      log.add(
        'automatic crash report not sent: the crash choice could not be '
        'read (${error.runtimeType})',
      );
      return null;
    }
    if (choice != CrashChoice.always) {
      log.add('automatic crash report not sent: choice=${choice.name}');
      return null;
    }
    await _ensureLayout();
    final nowMs = _clock().millisecondsSinceEpoch;
    final key = _keys.create();
    final report = Report(
      idempotencyKey: key,
      app: config.app,
      appVersion: _appVersion,
      platform: config.platform,
      kind: ReportKind.crash,
      reportedAt: formatUtcSeconds(DateTime.fromMillisecondsSinceEpoch(nowMs)),
      consent: const ReportConsent(diagnostics: false, screenshot: false),
      build: _build,
      osVersion: _osVersion,
      installId: _installId,
      clientVersion: _clientVersion,
      automatic: true,
      entryPoint: EntryPoint.crash,
      exception: _exception(crash),
      stackTrace: _stackTrace(crash),
      keepPrivate: true,
      trustedDevice: config.trustedDevice,
    );
    try {
      await _saveNote(
        key: key,
        report: report,
        createdAtMs: nowMs,
        automatic: true,
      );
    } on SaveFailedException {
      log.add('automatic crash report $key not saved');
      return null;
    }
    log.add('saved automatic crash report $key');
    _announceChange();
    return key;
  }

  Future<DrainResult> drain(DrainTrigger trigger) async {
    await _ensureLayout();
    return _drainer.run(trigger);
  }

  Future<int> waitingCount() async {
    await _ensureLayout();
    return (await _outbox.all()).where((entry) => entry.isNote).length;
  }

  Future<List<Receipt>> receipts() async {
    await _ensureLayout();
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

  Future<bool> withdraw(String key) async {
    await _ensureLayout();
    final entries = await _outbox.all();
    final note = entries.where((entry) => entry.isNote && entry.key == key);
    if (note.isEmpty) {
      log.add('withdraw $key: nothing is waiting under that key');
      return false;
    }
    final children = [
      for (final entry in entries)
        if (entry.parentKey == key) entry.key,
    ];
    if (!await _outbox.removeNoteWithChildren(key, children)) {
      log.add('withdraw $key: it is being sent, so it was left alone');
      return false;
    }
    log.add('withdrew $key');
    _announceChange();
    return true;
  }

  Future<void> dismissReceipt(String key) async {
    await _ensureLayout();
    await _receipts.remove(key);
    _announceChange();
  }

  Future<int> refreshReceipts() async {
    await _ensureLayout();
    final endpoint = config.endpointStatus;
    if (endpoint != EndpointStatus.ready) {
      log.add('receipt refresh not run: the endpoint is ${endpoint.name}');
      return 0;
    }
    final open = [
      for (final receipt in await _receipts.load())
        if (receipt.isOpen && receipt.reportId != null) receipt,
    ];
    if (open.isEmpty) {
      return 0;
    }
    final started = _clock();
    var changed = 0;
    var failures = 0;
    var handled = 0;
    var askOneByOne = _batchUnsupported;

    bool outOfTime() =>
        _clock().difference(started).inSeconds >=
        Protocol.retryPassBudgetSeconds;

    Future<void> apply(Receipt receipt, StatusReply reply) async {
      final next = await _receipts.updateExisting(
        receipt.key,
        (current) => current.withStatus(reply),
      );
      if (next == null) {
        log.add('receipt ${receipt.key} was dismissed while it was refreshed');
      } else if (next.state != receipt.state) {
        changed++;
      }
    }

    batching:
    while (!askOneByOne && handled < open.length) {
      if (outOfTime()) {
        log.add('receipt refresh stopped: out of time');
        break;
      }
      final chunk =
          open
              .skip(handled)
              .take(SchemaLimits.statusBatchRequestReportsMaxItems)
              .toList();
      final result = await _transport.fetchStatusBatch([
        for (final receipt in chunk) receipt.reportId!,
      ]);
      switch (result) {
        case BatchFound(:final reply):
          final byId = {for (final entry in reply.statuses) entry.id: entry};
          for (final receipt in chunk) {
            final entry = byId[receipt.reportId];
            if (entry != null) {
              await apply(
                receipt,
                StatusReply(
                  status: entry.status,
                  issueUrl: entry.issueUrl,
                  issueNumber: entry.issueNumber,
                  shippedIn: entry.shippedIn,
                ),
              );
            }
          }
          handled += chunk.length;
          failures = 0;
        case BatchUnavailable(reason: NotYetReason.notFound):
          _batchUnsupported = true;
          askOneByOne = true;
          failures = 0;
          log.add('this server has no batch status path: asking one by one');
        case BatchUnavailable(reason: NotYetReason.unrecognised):
          askOneByOne = true;
          failures = 0;
          log.add(
            'the batch status reply was not understood: '
            'asking one by one for this refresh',
          );
        case BatchUnavailable(reason: NotYetReason.offline):
          log.add('receipt refresh stopped: offline');
          break batching;
        case BatchUnavailable(:final reason):
          failures++;
          log.add('batch status failed (${reason.name}), failures=$failures');
          if (failures >= Protocol.retryStopAfterConsecutiveFailures) {
            log.add('receipt refresh stopped: too many failures in a row');
            break batching;
          }
      }
    }

    if (askOneByOne) {
      for (final receipt in open.skip(handled)) {
        if (outOfTime()) {
          log.add('receipt refresh stopped: out of time');
          break;
        }
        final result = await _transport.fetchStatus(receipt.reportId!);
        switch (result) {
          case StatusFound(:final reply):
            await apply(receipt, reply);
            failures = 0;
          case StatusUnavailable(reason: NotYetReason.notFound):
            log.add('receipt ${receipt.key}: the server does not know it yet');
            failures = 0;
          case StatusUnavailable(reason: NotYetReason.offline):
            log.add('receipt refresh stopped: offline');
            _announceIf(changed);
            return changed;
          case StatusUnavailable(:final reason):
            failures++;
            log.add('status failed (${reason.name}), failures=$failures');
            if (failures >= Protocol.retryStopAfterConsecutiveFailures) {
              log.add('receipt refresh stopped: too many failures in a row');
              _announceIf(changed);
              return changed;
            }
        }
      }
    }
    _announceIf(changed);
    return changed;
  }

  Future<CrashChoice> crashChoice() => _consent.read();

  Future<bool> shouldAskCrashQuestion() async =>
      await _consent.read() == CrashChoice.unset;

  Future<void> setCrashChoice(CrashChoice choice) async {
    log.add('crash choice set to ${choice.name}');
    await _consent.write(choice);
    if (choice != CrashChoice.always) {
      await _ensureLayout();
      final purged = await _outbox.purgeAutomatic();
      if (purged > 0) {
        log.add('dropped $purged waiting automatic report(s)');
        _announceChange();
      }
    }
  }

  String receiptText(Receipt receipt) => receiptLine(strings, receipt);

  Future<AfterSubmit> afterSubmit(
    SubmitResult submitted,
    DrainResult drained,
  ) async {
    final stillWaiting = await _outbox.exists(submitted.key);
    final String message;
    if (!stillWaiting) {
      message = strings.sheetThanks;
    } else if (drained.stop == DrainStop.notConfigured) {
      message = strings.sheetSavedNotConfigured;
    } else if (drained.stop == DrainStop.offline ||
        drained.stop == DrainStop.noSignal) {
      message = strings.sheetSavedOffline;
    } else {
      message = strings.sheetSaved;
    }
    String? line;
    for (final receipt in await receipts()) {
      if (receipt.key == submitted.key) {
        line = receiptText(receipt);
      }
    }
    return AfterSubmit(message: message, receiptLine: line);
  }

  Future<void> _ensureLayout() => _layoutReady ??= _migrateOnce();

  Future<void> _migrateOnce() async {
    try {
      await _migration.ensureCurrent();
    } on Object catch (error) {
      log.add('storage layout check failed: ${error.runtimeType}');
      _layoutReady = null;
    }
  }

  void _announceChange() {
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }

  void _announceIf(int changed) {
    if (changed > 0) {
      _announceChange();
    }
  }

  Future<void> _saveNote({
    required String key,
    required Report report,
    required int createdAtMs,
    required bool automatic,
    String? title,
  }) async {
    try {
      final body = canonicalJson(report.toJson());
      await _outbox.put(
        OutboxEntry(
          key: key,
          kind: OutboxKind.note,
          path: Protocol.pathsReports,
          createdAtMs: createdAtMs,
          bodyBytes: utf8Length(body),
          title: title,
          automatic: automatic,
        ),
        body,
      );
    } on Object catch (error) {
      log.add('save failed for $key: ${error.runtimeType}');
      throw SaveFailedException(strings.sheetSaveFailed, cause: error);
    }
  }

  Future<SkipReason?> _diagnosticsReason(
    Map<String, Object?> diagnostics, {
    required String parentKey,
    required String key,
    required int createdAtMs,
  }) async {
    try {
      if (utf8Length(canonicalJson(diagnostics)) >
          Protocol.limitsDiagnosticsMaxBytes) {
        return SkipReason.tooLarge;
      }
    } on ArgumentError catch (error) {
      log.add('diagnostics for $parentKey cannot be written: ${error.message}');
      return SkipReason.notSaved;
    }
    return _putAttachment(
      parentKey: parentKey,
      key: key,
      kind: OutboxKind.diagnostics,
      upload: AttachmentUpload(
        idempotencyKey: key,
        reportKey: parentKey,
        app: config.app,
        kind: AttachmentKind.diagnostics,
        diagnostics: diagnostics,
      ),
      createdAtMs: createdAtMs,
    );
  }

  Future<SkipReason?> _putAttachment({
    required String parentKey,
    required String key,
    required OutboxKind kind,
    required AttachmentUpload upload,
    required int createdAtMs,
  }) async {
    try {
      final body = canonicalJson(upload.toJson());
      await _outbox.put(
        OutboxEntry(
          key: key,
          kind: kind,
          path: Protocol.pathsAttachments,
          createdAtMs: createdAtMs,
          bodyBytes: utf8Length(body),
          parentKey: parentKey,
        ),
        body,
      );
      return null;
    } on Object catch (error) {
      log.add('attachment $key not saved: ${error.runtimeType}');
      return SkipReason.notSaved;
    }
  }

  ScreenshotPart _cappedScreenshot(ScreenshotPart part) => ScreenshotPart(
    name: truncateCodePoints(
      part.name,
      SchemaLimits.screenshotPartNameMaxLength,
    ),
    mimeType: truncateCodePoints(
      part.mimeType,
      SchemaLimits.screenshotPartMimeTypeMaxLength,
    ),
    base64: part.base64,
    width: part.width,
    height: part.height,
    extra: part.extra,
  );

  String get _appVersion => truncateCodePoints(
    config.appVersion,
    SchemaLimits.reportAppVersionMaxLength,
  );

  String? get _build =>
      _capped(config.build, SchemaLimits.reportBuildMaxLength);

  String? get _osVersion =>
      _capped(config.osVersion, SchemaLimits.reportOsVersionMaxLength);

  String? get _installId =>
      _capped(config.installId, SchemaLimits.reportInstallIdMaxLength);

  String get _clientVersion => truncateCodePoints(
    audimusClientId,
    SchemaLimits.reportClientVersionMaxLength,
  );

  String? _capped(String? value, int max) =>
      value == null ? null : truncateCodePoints(value, max);

  String? _exception(CrashInfo? crash) =>
      crash == null
          ? null
          : truncateCodePoints(
            crash.errorType,
            SchemaLimits.reportExceptionMaxLength,
          );

  String? _stackTrace(CrashInfo? crash) {
    final trace = crash?.stackTrace;
    if (trace == null) {
      return null;
    }
    return truncateCodePoints(trace, SchemaLimits.reportStackTraceMaxLength);
  }
}
