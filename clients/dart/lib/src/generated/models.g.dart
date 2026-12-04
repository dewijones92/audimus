// dart format off

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String) {
    return value;
  }
  throw FormatException('Expected "$key" to be a string.', value);
}

String? _optionalString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Expected "$key" to be a string.', value);
}

int? _optionalInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  throw FormatException('Expected "$key" to be a whole number.', value);
}

int _intOr(Map<String, Object?> json, String key, int fallback) {
  return _optionalInt(json, key) ?? fallback;
}

bool _requiredBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected "$key" to be true or false.', value);
}

bool? _optionalBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  throw FormatException('Expected "$key" to be true or false.', value);
}

bool _boolOr(Map<String, Object?> json, String key, bool fallback) {
  return _optionalBool(json, key) ?? fallback;
}

Map<String, Object?> _asObject(Object? value, String key) {
  if (value is Map<String, Object?>) {
    return value;
  }
  throw FormatException('Expected "$key" to be an object.', value);
}

Map<String, Object?> _requiredObject(Map<String, Object?> json, String key) {
  return _asObject(json[key], key);
}

Map<String, Object?>? _optionalObject(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  return _asObject(value, key);
}

List<Object?> _asList(Object? value, String key) {
  if (value is List<Object?>) {
    return value;
  }
  throw FormatException('Expected "$key" to be a list.', value);
}

List<Object?>? _optionalList(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  return _asList(value, key);
}

T? _mapOptional<S, T>(S? value, T Function(S) convert) {
  if (value == null) {
    return null;
  }
  return convert(value);
}

Map<String, Object?> _unknownFields(
  Map<String, Object?> json,
  Set<String> known,
) {
  return {
    for (final entry in json.entries)
      if (!known.contains(entry.key)) entry.key: entry.value,
  };
}

enum ReportPlatform {
  android('android'),
  ios('ios'),
  web('web'),
  desktop('desktop'),
  other('other');

  const ReportPlatform(this.wire);

  final String wire;

  static ReportPlatform fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    return ReportPlatform.other;
  }
}

enum ReportKind {
  feedback('feedback'),
  crash('crash'),
  diagnostics('diagnostics');

  const ReportKind(this.wire);

  final String wire;

  static ReportKind fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    throw FormatException('Unknown ReportKind value.', value);
  }
}

enum EntryPoint {
  settings('settings'),
  menu('menu'),
  crash('crash'),
  item('item'),
  other('other');

  const EntryPoint(this.wire);

  final String wire;

  static EntryPoint fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    return EntryPoint.other;
  }
}

enum AttachmentKind {
  screenshot('screenshot'),
  diagnostics('diagnostics');

  const AttachmentKind(this.wire);

  final String wire;

  static AttachmentKind fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    throw FormatException('Unknown AttachmentKind value.', value);
  }
}

enum ReceiptStatus {
  queued('queued'),
  held('held'),
  live('live'),
  shipped('shipped'),
  unknown('unknown');

  const ReceiptStatus(this.wire);

  final String wire;

  static ReceiptStatus fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    return ReceiptStatus.unknown;
  }
}

final class Report {
  const Report({
    required this.idempotencyKey,
    required this.app,
    required this.appVersion,
    required this.platform,
    required this.kind,
    required this.reportedAt,
    required this.consent,
    this.schemaVersion = 1,
    this.build,
    this.osVersion,
    this.installId,
    this.automatic = false,
    this.entryPoint,
    this.note,
    this.email,
    this.item,
    this.exception,
    this.stackTrace,
    this.keepPrivate = false,
    this.trustedDevice = false,
    this.screenshots,
    this.diagnostics,
    this.extra = const <String, Object?>{},
  });

  final String idempotencyKey;
  final String app;
  final String appVersion;
  final ReportPlatform platform;
  final ReportKind kind;
  final String reportedAt;
  final ReportConsent consent;
  final int schemaVersion;
  final String? build;
  final String? osVersion;
  final String? installId;
  final bool automatic;
  final EntryPoint? entryPoint;
  final String? note;
  final String? email;
  final ReportItem? item;
  final String? exception;
  final String? stackTrace;
  final bool keepPrivate;
  final bool trustedDevice;
  final List<ScreenshotPart>? screenshots;
  final Map<String, Object?>? diagnostics;
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'idempotencyKey', 'app', 'appVersion', 'platform', 'kind', 'reportedAt', 'consent', 'schemaVersion', 'build', 'osVersion', 'installId', 'automatic', 'entryPoint', 'note', 'email', 'item', 'exception', 'stackTrace', 'keepPrivate', 'trustedDevice', 'screenshots', 'diagnostics'};

  factory Report.fromJson(Map<String, Object?> json) {
    return Report(
      idempotencyKey: _requiredString(json, 'idempotencyKey'),
      app: _requiredString(json, 'app'),
      appVersion: _requiredString(json, 'appVersion'),
      platform: ReportPlatform.fromWire(_requiredString(json, 'platform')),
      kind: ReportKind.fromWire(_requiredString(json, 'kind')),
      reportedAt: _requiredString(json, 'reportedAt'),
      consent: ReportConsent.fromJson(_requiredObject(json, 'consent')),
      schemaVersion: _intOr(json, 'schemaVersion', 1),
      build: _optionalString(json, 'build'),
      osVersion: _optionalString(json, 'osVersion'),
      installId: _optionalString(json, 'installId'),
      automatic: _boolOr(json, 'automatic', false),
      entryPoint: _mapOptional(_optionalString(json, 'entryPoint'), EntryPoint.fromWire),
      note: _optionalString(json, 'note'),
      email: _optionalString(json, 'email'),
      item: _mapOptional(_optionalObject(json, 'item'), ReportItem.fromJson),
      exception: _optionalString(json, 'exception'),
      stackTrace: _optionalString(json, 'stackTrace'),
      keepPrivate: _boolOr(json, 'keepPrivate', false),
      trustedDevice: _boolOr(json, 'trustedDevice', false),
      screenshots: _mapOptional(_optionalList(json, 'screenshots'), (items) => [for (final item in items) ScreenshotPart.fromJson(_asObject(item, 'screenshots'))]),
      diagnostics: _optionalObject(json, 'diagnostics'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'idempotencyKey': idempotencyKey,
      'app': app,
      'appVersion': appVersion,
      'platform': platform.wire,
      'kind': kind.wire,
      'reportedAt': reportedAt,
      'consent': consent.toJson(),
      'schemaVersion': schemaVersion,
      if (build case final value?) 'build': value,
      if (osVersion case final value?) 'osVersion': value,
      if (installId case final value?) 'installId': value,
      'automatic': automatic,
      if (entryPoint case final value?) 'entryPoint': value.wire,
      if (note case final value?) 'note': value,
      if (email case final value?) 'email': value,
      if (item case final value?) 'item': value.toJson(),
      if (exception case final value?) 'exception': value,
      if (stackTrace case final value?) 'stackTrace': value,
      'keepPrivate': keepPrivate,
      'trustedDevice': trustedDevice,
      if (screenshots case final value?) 'screenshots': [for (final entry in value) entry.toJson()],
      if (diagnostics case final value?) 'diagnostics': value,
    };
  }
}

final class ReportItem {
  const ReportItem({
    this.kind,
    this.id,
    this.title,
    this.extra = const <String, Object?>{},
  });

  final String? kind;
  final String? id;
  final String? title;
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'kind', 'id', 'title'};

  factory ReportItem.fromJson(Map<String, Object?> json) {
    return ReportItem(
      kind: _optionalString(json, 'kind'),
      id: _optionalString(json, 'id'),
      title: _optionalString(json, 'title'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      if (kind case final value?) 'kind': value,
      if (id case final value?) 'id': value,
      if (title case final value?) 'title': value,
    };
  }
}

final class ReportConsent {
  const ReportConsent({
    required this.diagnostics,
    required this.screenshot,
    this.extra = const <String, Object?>{},
  });

  final bool diagnostics;
  final bool screenshot;
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'diagnostics', 'screenshot'};

  factory ReportConsent.fromJson(Map<String, Object?> json) {
    return ReportConsent(
      diagnostics: _requiredBool(json, 'diagnostics'),
      screenshot: _requiredBool(json, 'screenshot'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'diagnostics': diagnostics,
      'screenshot': screenshot,
    };
  }
}

final class ScreenshotPart {
  const ScreenshotPart({
    required this.name,
    required this.mimeType,
    required this.base64,
    this.width,
    this.height,
    this.extra = const <String, Object?>{},
  });

  final String name;
  final String mimeType;
  final String base64;
  final int? width;
  final int? height;
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'name', 'mimeType', 'base64', 'width', 'height'};

  factory ScreenshotPart.fromJson(Map<String, Object?> json) {
    return ScreenshotPart(
      name: _requiredString(json, 'name'),
      mimeType: _requiredString(json, 'mimeType'),
      base64: _requiredString(json, 'base64'),
      width: _optionalInt(json, 'width'),
      height: _optionalInt(json, 'height'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'name': name,
      'mimeType': mimeType,
      'base64': base64,
      if (width case final value?) 'width': value,
      if (height case final value?) 'height': value,
    };
  }
}

final class AttachmentUpload {
  const AttachmentUpload({
    required this.idempotencyKey,
    required this.reportKey,
    required this.app,
    required this.kind,
    this.schemaVersion = 1,
    this.screenshot,
    this.diagnostics,
    this.extra = const <String, Object?>{},
  });

  final String idempotencyKey;
  final String reportKey;
  final String app;
  final AttachmentKind kind;
  final int schemaVersion;
  final ScreenshotPart? screenshot;
  final Map<String, Object?>? diagnostics;
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'idempotencyKey', 'reportKey', 'app', 'kind', 'schemaVersion', 'screenshot', 'diagnostics'};

  factory AttachmentUpload.fromJson(Map<String, Object?> json) {
    return AttachmentUpload(
      idempotencyKey: _requiredString(json, 'idempotencyKey'),
      reportKey: _requiredString(json, 'reportKey'),
      app: _requiredString(json, 'app'),
      kind: AttachmentKind.fromWire(_requiredString(json, 'kind')),
      schemaVersion: _intOr(json, 'schemaVersion', 1),
      screenshot: _mapOptional(_optionalObject(json, 'screenshot'), ScreenshotPart.fromJson),
      diagnostics: _optionalObject(json, 'diagnostics'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'idempotencyKey': idempotencyKey,
      'reportKey': reportKey,
      'app': app,
      'kind': kind.wire,
      'schemaVersion': schemaVersion,
      if (screenshot case final value?) 'screenshot': value.toJson(),
      if (diagnostics case final value?) 'diagnostics': value,
    };
  }
}

final class AcceptedReply {
  const AcceptedReply({
    required this.id,
    this.duplicate = false,
    this.extra = const <String, Object?>{},
  });

  final String id;
  final bool duplicate;
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'id', 'duplicate'};

  factory AcceptedReply.fromJson(Map<String, Object?> json) {
    return AcceptedReply(
      id: _requiredString(json, 'id'),
      duplicate: _boolOr(json, 'duplicate', false),
      extra: _unknownFields(json, _knownFields),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'id': id,
      'duplicate': duplicate,
    };
  }
}

final class RefusalReply {
  const RefusalReply({
    required this.refused,
    this.detail,
    this.extra = const <String, Object?>{},
  });

  final String refused;
  final String? detail;
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'refused', 'detail'};

  factory RefusalReply.fromJson(Map<String, Object?> json) {
    return RefusalReply(
      refused: _requiredString(json, 'refused'),
      detail: _optionalString(json, 'detail'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'refused': refused,
      if (detail case final value?) 'detail': value,
    };
  }
}

final class StatusReply {
  const StatusReply({
    required this.status,
    this.issueUrl,
    this.issueNumber,
    this.shippedIn,
    this.extra = const <String, Object?>{},
  });

  final ReceiptStatus status;
  final String? issueUrl;
  final int? issueNumber;
  final String? shippedIn;
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'status', 'issueUrl', 'issueNumber', 'shippedIn'};

  factory StatusReply.fromJson(Map<String, Object?> json) {
    return StatusReply(
      status: ReceiptStatus.fromWire(_requiredString(json, 'status')),
      issueUrl: _optionalString(json, 'issueUrl'),
      issueNumber: _optionalInt(json, 'issueNumber'),
      shippedIn: _optionalString(json, 'shippedIn'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'status': status.wire,
      if (issueUrl case final value?) 'issueUrl': value,
      if (issueNumber case final value?) 'issueNumber': value,
      if (shippedIn case final value?) 'shippedIn': value,
    };
  }
}

abstract final class SchemaLimits {
  static const String reportIdempotencyKeyPattern = r'^[A-Za-z0-9._-]{1,128}$';
  static const String reportAppPattern = r'^[a-z0-9][a-z0-9-]{0,62}$';
  static const int reportAppVersionMaxLength = 64;
  static const int reportAppVersionMinLength = 1;
  static const int reportBuildMaxLength = 64;
  static const int reportOsVersionMaxLength = 64;
  static const int reportInstallIdMaxLength = 64;
  static const String reportReportedAtPattern = r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$';
  static const int reportNoteMaxLength = 4000;
  static const int reportEmailMaxLength = 254;
  static const int reportExceptionMaxLength = 200;
  static const int reportStackTraceMaxLength = 100000;
  static const int reportScreenshotsMaxItems = 3;
  static const int reportItemKindMaxLength = 64;
  static const int reportItemIdMaxLength = 200;
  static const int reportItemTitleMaxLength = 200;
  static const int screenshotPartNameMaxLength = 200;
  static const int screenshotPartMimeTypeMaxLength = 100;
  static const String attachmentUploadIdempotencyKeyPattern = r'^[A-Za-z0-9._-]{1,128}$';
  static const String attachmentUploadReportKeyPattern = r'^[A-Za-z0-9._-]{1,128}$';
  static const String attachmentUploadAppPattern = r'^[a-z0-9][a-z0-9-]{0,62}$';
  static const int acceptedReplyIdMinLength = 1;
}
