import 'config.dart';
import 'generated/models.g.dart';
import 'generated/protocol.g.dart';
import 'generated/strings.g.dart';
import 'issue_text.dart';
import 'text.dart';

final class SheetState {
  const SheetState._({
    required this.config,
    required this.reportKey,
    required this.entryPoint,
    required this.prefill,
    required this.note,
    required this.email,
    required this.includeDiagnostics,
    required this.includeScreenshot,
    required this.keepPrivateTicked,
    required this.item,
    required this.crash,
  });

  factory SheetState.open(
    AudimusConfig config, {
    required String reportKey,
    EntryPoint? entryPoint,
    ReportItem? item,
    CrashInfo? crash,
    bool rememberedDiagnostics = false,
    AudimusStrings strings = const AudimusStringsEn(),
  }) {
    final resolvedEntry =
        entryPoint ??
        (crash != null
            ? EntryPoint.crash
            : item != null
            ? EntryPoint.item
            : EntryPoint.menu);
    final prefill =
        crash == null
            ? ''
            : strings.crashPrefill(
              app: config.appName,
              errorType: crash.errorType,
            );
    return SheetState._(
      config: config,
      reportKey: reportKey,
      entryPoint: resolvedEntry,
      prefill: prefill,
      note: prefill,
      email: '',
      includeDiagnostics: rememberedDiagnostics,
      includeScreenshot: false,
      keepPrivateTicked: config.trustedDevice,
      item: item,
      crash: crash,
    );
  }

  final AudimusConfig config;
  final String reportKey;
  final String prefill;
  final EntryPoint entryPoint;
  final String note;
  final String email;
  final bool includeDiagnostics;
  final bool includeScreenshot;
  final bool keepPrivateTicked;
  final ReportItem? item;
  final CrashInfo? crash;

  ReportKind get kind => crash == null ? ReportKind.feedback : ReportKind.crash;

  String heading(AudimusStrings strings) =>
      crash == null
          ? strings.sheetTitle(app: config.appName)
          : strings.crashTitle(app: config.appName);

  bool get isCrash => crash != null;

  bool get keepPrivateVisible => config.trustedDevice && !isCrash;

  bool get keepPrivate => config.trustedDevice && keepPrivateTicked;

  bool get isPrivate => keepPrivate || isCrash;

  bool get publicNoticeRequired => !isPrivate;

  String get trimmedNote => trimAscii(note);

  String get trimmedEmail => trimAscii(email);

  bool get noteTooLong =>
      codePointCount(trimmedNote) > SchemaLimits.reportNoteMaxLength;

  bool get emailValid => trimmedEmail.isEmpty || looksLikeEmail(trimmedEmail);

  bool get noteUntouched =>
      prefill.isNotEmpty && trimmedNote == trimAscii(prefill);

  bool get canSend =>
      trimmedNote.isNotEmpty && !noteUntouched && !noteTooLong && emailValid;

  bool get githubLinkVisible => !isPrivate && trimmedNote.isNotEmpty;

  PublicReport get publicReport => PublicReport(
    note: note,
    app: config.app,
    appVersion: config.appVersion,
    platform: config.platform.wire,
    item: cappedItem(item),
  );

  String? githubUrl() =>
      githubLinkVisible
          ? githubNewIssueUrl(
            config.githubRepo,
            publicReport,
            Protocol.githubMaxUrlLength,
          )
          : null;

  SheetState withNote(String value) => _copy(note: value);

  SheetState withEmail(String value) => _copy(email: value);

  SheetState withDiagnostics(bool value) => _copy(includeDiagnostics: value);

  SheetState withScreenshot(bool value) => _copy(includeScreenshot: value);

  SheetState withKeepPrivate(bool value) =>
      config.trustedDevice ? _copy(keepPrivateTicked: value) : this;

  SheetState removeItem() => _copy(clearItem: true);

  SheetState attachItem(ReportItem value) => _copy(item: value);

  SheetState _copy({
    String? note,
    String? email,
    bool? includeDiagnostics,
    bool? includeScreenshot,
    bool? keepPrivateTicked,
    ReportItem? item,
    bool clearItem = false,
  }) => SheetState._(
    config: config,
    reportKey: reportKey,
    entryPoint: entryPoint,
    prefill: prefill,
    note: note ?? this.note,
    email: email ?? this.email,
    includeDiagnostics: includeDiagnostics ?? this.includeDiagnostics,
    includeScreenshot: includeScreenshot ?? this.includeScreenshot,
    keepPrivateTicked: keepPrivateTicked ?? this.keepPrivateTicked,
    item: clearItem ? null : (item ?? this.item),
    crash: crash,
  );
}
