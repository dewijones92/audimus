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

List<Object?> _requiredList(Map<String, Object?> json, String key) {
  return _asList(json[key], key);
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

/// The kind of platform an app runs on. An unrecognised value is read as other.
enum ReportPlatform {
  /// An Android app.
  android('android'),
  /// An iOS app.
  ios('ios'),
  /// A web app in a browser.
  web('web'),
  /// A desktop app.
  desktop('desktop'),
  /// Any other platform, and what an unrecognised value is read as.
  other('other');

  const ReportPlatform(this.wire);

  /// The value that is sent on the wire.
  final String wire;

  /// Reads a wire value. An unrecognised value is read as `other`.
  static ReportPlatform fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    return ReportPlatform.other;
  }
}

/// What sort of report it is.
enum ReportKind {
  /// A note the person wrote.
  feedback('feedback'),
  /// A report about an error that stopped the app. It is never posted as a public issue.
  crash('crash'),
  /// A report that carries diagnostics.
  diagnostics('diagnostics');

  const ReportKind(this.wire);

  /// The value that is sent on the wire.
  final String wire;

  /// Reads a wire value. An unrecognised value throws a `FormatException`.
  static ReportKind fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    throw FormatException('Unknown ReportKind value.', value);
  }
}

/// Where in the app the feedback sheet was opened from. An unrecognised value is read as other.
enum EntryPoint {
  /// Opened from the app's settings.
  settings('settings'),
  /// Opened from a menu or button.
  menu('menu'),
  /// Opened after a crash.
  crash('crash'),
  /// Opened from an item, so the report is about that item.
  item('item'),
  /// Opened from anywhere else, and what an unrecognised value is read as.
  other('other');

  const EntryPoint(this.wire);

  /// The value that is sent on the wire.
  final String wire;

  /// Reads a wire value. An unrecognised value is read as `other`.
  static EntryPoint fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    return EntryPoint.other;
  }
}

/// What an attachment holds.
enum AttachmentKind {
  /// A screenshot image.
  screenshot('screenshot'),
  /// A diagnostics object.
  diagnostics('diagnostics');

  const AttachmentKind(this.wire);

  /// The value that is sent on the wire.
  final String wire;

  /// Reads a wire value. An unrecognised value throws a `FormatException`.
  static AttachmentKind fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    throw FormatException('Unknown AttachmentKind value.', value);
  }
}

/// How a stored report is getting on, as the server tells it. An unrecognised value is read as unknown.
enum ReceiptStatus {
  /// The server has the report and has not published it yet. A client shows it as still being checked.
  queued('queued'),
  /// The server has the report and is holding it back for now. A client shows it as still being checked.
  held('held'),
  /// The report is public as an issue, and the reply has its address.
  live('live'),
  /// The change it led to has been released, and the reply names the version.
  shipped('shipped'),
  /// The report was looked at and closed without a change. A client shows it as closed and stops asking about it.
  closed('closed'),
  /// The server does not say, and what an unrecognised value is read as. A client keeps whatever it last showed for the report.
  unknown('unknown');

  const ReceiptStatus(this.wire);

  /// The value that is sent on the wire.
  final String wire;

  /// Reads a wire value. An unrecognised value is read as `unknown`.
  static ReceiptStatus fromWire(String value) {
    for (final candidate in values) {
      if (candidate.wire == value) {
        return candidate;
      }
    }
    return ReceiptStatus.unknown;
  }
}

/// The shared core of everything a client sends. Within v1 the schema only grows. A receiver keeps unknown fields and never refuses a report for having them.
final class Report {
  /// Creates a `Report`.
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
    this.clientVersion,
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

  /// Chosen once per report on the device. A repeat of the same key is answered with the id already given and stores nothing.
  final String idempotencyKey;
  /// The app id. Which repository it maps to is server configuration, never part of the contract.
  final String app;
  /// The version of the app that sent the report.
  final String appVersion;
  /// The kind of platform the app was running on.
  final ReportPlatform platform;
  /// What sort of report this is. A server never posts a report of kind crash as a public issue.
  final ReportKind kind;
  /// UTC, whole seconds.
  final String reportedAt;
  /// What the person agreed to share with this report.
  final ReportConsent consent;
  /// The contract version the sender speaks.
  final int schemaVersion;
  /// The app's build number, when it has one.
  final String? build;
  /// A short description of the operating system or browser version.
  final String? osVersion;
  /// A random id made on the device. Never derived from the person.
  final String? installId;
  /// The client kit that sent the report, as its name and version, such as audimus-dart/0.2.0. It tells a server which kit a report came from and is never shown publicly.
  final String? clientVersion;
  /// True when the person did not write this report, so it is an error report sent after they agreed. A server never posts an automatic report as a public issue.
  final bool automatic;
  /// Where in the app the person opened the feedback sheet from.
  final EntryPoint? entryPoint;
  /// The person's own words. They are posted publicly, unless the report is automatic, is of kind crash or asks to be kept private.
  final String? note;
  /// An optional address for a reply. Never goes into a public issue.
  final String? email;
  /// The thing in the app the note is about, when the sheet was opened from one. Only its title, or its id when it has no title, appears in the public issue.
  final ReportItem? item;
  /// The error type of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused.
  final String? exception;
  /// The stack trace of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused.
  final String? stackTrace;
  /// A request to keep this report off GitHub. A server never posts a report as a public issue when this is true. When it does not trust the device it holds the report instead of ignoring the request, so a request is never turned into a public post. A client sets it true for every automatic report.
  final bool keepPrivate;
  /// What the app believed about the device when the note was written. Informational: the server decides for itself.
  final bool trustedDevice;
  /// Inline screenshots, for senders that make one request. Clients in this kit send each as its own attachment.
  final List<ScreenshotPart>? screenshots;
  /// Opaque and per app. Only present when the person ticked the box.
  final Map<String, Object?>? diagnostics;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'idempotencyKey', 'app', 'appVersion', 'platform', 'kind', 'reportedAt', 'consent', 'schemaVersion', 'build', 'osVersion', 'installId', 'clientVersion', 'automatic', 'entryPoint', 'note', 'email', 'item', 'exception', 'stackTrace', 'keepPrivate', 'trustedDevice', 'screenshots', 'diagnostics'};

  /// Reads a `Report` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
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
      clientVersion: _optionalString(json, 'clientVersion'),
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

  /// The JSON form. Fields kept in `extra` are written back.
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
      if (clientVersion case final value?) 'clientVersion': value,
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

/// The thing in the app that a note is about, such as a lesson, a recipe or a track.
final class ReportItem {
  /// Creates a `ReportItem`.
  const ReportItem({
    this.kind,
    this.id,
    this.title,
    this.extra = const <String, Object?>{},
  });

  /// What sort of item it is, in the app's own words.
  final String? kind;
  /// The app's own id for the item.
  final String? id;
  /// A readable name for the item. It is what the public issue shows when it is present.
  final String? title;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'kind', 'id', 'title'};

  /// Reads a `ReportItem` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory ReportItem.fromJson(Map<String, Object?> json) {
    return ReportItem(
      kind: _optionalString(json, 'kind'),
      id: _optionalString(json, 'id'),
      title: _optionalString(json, 'title'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      if (kind case final value?) 'kind': value,
      if (id case final value?) 'id': value,
      if (title case final value?) 'title': value,
    };
  }
}

/// What the person agreed to share. Diagnostics and screenshots are sent only when their box is true.
final class ReportConsent {
  /// Creates a `ReportConsent`.
  const ReportConsent({
    required this.diagnostics,
    required this.screenshot,
    this.extra = const <String, Object?>{},
  });

  /// True when the person ticked the box to include diagnostics.
  final bool diagnostics;
  /// True when the person ticked the box to attach a screenshot.
  final bool screenshot;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'diagnostics', 'screenshot'};

  /// Reads a `ReportConsent` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory ReportConsent.fromJson(Map<String, Object?> json) {
    return ReportConsent(
      diagnostics: _requiredBool(json, 'diagnostics'),
      screenshot: _requiredBool(json, 'screenshot'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'diagnostics': diagnostics,
      'screenshot': screenshot,
    };
  }
}

/// One screenshot, as the app made it.
final class ScreenshotPart {
  /// Creates a `ScreenshotPart`.
  const ScreenshotPart({
    required this.name,
    required this.mimeType,
    required this.base64,
    this.width,
    this.height,
    this.extra = const <String, Object?>{},
  });

  /// A file name for the screenshot.
  final String name;
  /// The media type of the image, such as image/jpeg.
  final String mimeType;
  /// The image bytes, base64 encoded. The decoded image may be at most the screenshot byte limit in the protocol constants.
  final String base64;
  /// The width of the image in pixels.
  final int? width;
  /// The height of the image in pixels.
  final int? height;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'name', 'mimeType', 'base64', 'width', 'height'};

  /// Reads a `ScreenshotPart` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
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

  /// The JSON form. Fields kept in `extra` are written back.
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

/// A screenshot or diagnostics sent on its own, after the report it belongs to.
final class AttachmentUpload {
  /// Creates a `AttachmentUpload`.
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

  /// Chosen once per attachment on the device. A repeat of the same key is answered with the id already given and stores nothing.
  final String idempotencyKey;
  /// The idempotency key of the report this belongs to.
  final String reportKey;
  /// The app id, the same as in the report this belongs to.
  final String app;
  /// Whether this attachment holds a screenshot or diagnostics.
  final AttachmentKind kind;
  /// The contract version the sender speaks.
  final int schemaVersion;
  /// The screenshot, when the kind is screenshot.
  final ScreenshotPart? screenshot;
  /// The diagnostics, when the kind is diagnostics. Opaque and per app.
  final Map<String, Object?>? diagnostics;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'idempotencyKey', 'reportKey', 'app', 'kind', 'schemaVersion', 'screenshot', 'diagnostics'};

  /// Reads a `AttachmentUpload` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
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

  /// The JSON form. Fields kept in `extra` are written back.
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

/// The server's answer when it has stored a report or an attachment. A reply counts as accepted only when it is a 2xx whose JSON body has a non-empty string id.
final class AcceptedReply {
  /// Creates a `AcceptedReply`.
  const AcceptedReply({
    required this.id,
    this.duplicate = false,
    this.extra = const <String, Object?>{},
  });

  /// The server's id for what it stored.
  final String id;
  /// True when the server already had this idempotency key and has answered with the id it gave before.
  final bool duplicate;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'id', 'duplicate'};

  /// Reads a `AcceptedReply` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory AcceptedReply.fromJson(Map<String, Object?> json) {
    return AcceptedReply(
      id: _requiredString(json, 'id'),
      duplicate: _boolOr(json, 'duplicate', false),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'id': id,
      'duplicate': duplicate,
    };
  }
}

/// The server's final no. A 4xx counts as a refusal only when its body is JSON with a string refused field and its status is not one of the statuses the protocol says are never final.
final class RefusalReply {
  /// Creates a `RefusalReply`.
  const RefusalReply({
    required this.refused,
    this.detail,
    this.extra = const <String, Object?>{},
  });

  /// A short reason the server cannot accept it.
  final String refused;
  /// More detail for a person or a log. Optional.
  final String? detail;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'refused', 'detail'};

  /// Reads a `RefusalReply` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory RefusalReply.fromJson(Map<String, Object?> json) {
    return RefusalReply(
      refused: _requiredString(json, 'refused'),
      detail: _optionalString(json, 'detail'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'refused': refused,
      if (detail case final value?) 'detail': value,
    };
  }
}

/// The server's answer when a client asks how a stored report is getting on.
final class StatusReply {
  /// Creates a `StatusReply`.
  const StatusReply({
    required this.status,
    this.issueUrl,
    this.issueNumber,
    this.shippedIn,
    this.extra = const <String, Object?>{},
  });

  /// How the report is getting on.
  final ReceiptStatus status;
  /// The address of the public issue, once there is one.
  final String? issueUrl;
  /// The number of the public issue on GitHub.
  final int? issueNumber;
  /// A version number, with or without a leading v.
  final String? shippedIn;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'status', 'issueUrl', 'issueNumber', 'shippedIn'};

  /// Reads a `StatusReply` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory StatusReply.fromJson(Map<String, Object?> json) {
    return StatusReply(
      status: ReceiptStatus.fromWire(_requiredString(json, 'status')),
      issueUrl: _optionalString(json, 'issueUrl'),
      issueNumber: _optionalInt(json, 'issueNumber'),
      shippedIn: _optionalString(json, 'shippedIn'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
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

/// One report a client asks about in a batch.
final class StatusBatchQuery {
  /// Creates a `StatusBatchQuery`.
  const StatusBatchQuery({
    required this.id,
    this.extra = const <String, Object?>{},
  });

  /// The id the server gave when it accepted the report.
  final String id;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'id'};

  /// Reads a `StatusBatchQuery` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory StatusBatchQuery.fromJson(Map<String, Object?> json) {
    return StatusBatchQuery(
      id: _requiredString(json, 'id'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'id': id,
    };
  }
}

/// A client's question about several reports at once.
final class StatusBatchRequest {
  /// Creates a `StatusBatchRequest`.
  const StatusBatchRequest({
    required this.reports,
    this.extra = const <String, Object?>{},
  });

  /// The reports to ask about, at most the number this field allows.
  final List<StatusBatchQuery> reports;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'reports'};

  /// Reads a `StatusBatchRequest` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory StatusBatchRequest.fromJson(Map<String, Object?> json) {
    return StatusBatchRequest(
      reports: (() { final items = _requiredList(json, 'reports'); return [for (final item in items) StatusBatchQuery.fromJson(_asObject(item, 'reports'))]; })(),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'reports': [for (final entry in reports) entry.toJson()],
    };
  }
}

/// How one report is getting on, inside a batch reply.
final class StatusBatchEntry {
  /// Creates a `StatusBatchEntry`.
  const StatusBatchEntry({
    required this.id,
    required this.status,
    this.issueUrl,
    this.issueNumber,
    this.shippedIn,
    this.extra = const <String, Object?>{},
  });

  /// The id of the report this entry is about.
  final String id;
  /// How the report is getting on.
  final ReceiptStatus status;
  /// The address of the public issue, once there is one.
  final String? issueUrl;
  /// The number of the public issue on GitHub.
  final int? issueNumber;
  /// A version number, with or without a leading v.
  final String? shippedIn;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'id', 'status', 'issueUrl', 'issueNumber', 'shippedIn'};

  /// Reads a `StatusBatchEntry` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory StatusBatchEntry.fromJson(Map<String, Object?> json) {
    return StatusBatchEntry(
      id: _requiredString(json, 'id'),
      status: ReceiptStatus.fromWire(_requiredString(json, 'status')),
      issueUrl: _optionalString(json, 'issueUrl'),
      issueNumber: _optionalInt(json, 'issueNumber'),
      shippedIn: _optionalString(json, 'shippedIn'),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'id': id,
      'status': status.wire,
      if (issueUrl case final value?) 'issueUrl': value,
      if (issueNumber case final value?) 'issueNumber': value,
      if (shippedIn case final value?) 'shippedIn': value,
    };
  }
}

/// The server's answer to a batch question. A report the server does not know yet is left out, and the client asks again later.
final class StatusBatchReply {
  /// Creates a `StatusBatchReply`.
  const StatusBatchReply({
    required this.statuses,
    this.extra = const <String, Object?>{},
  });

  /// One entry for each report the server knows.
  final List<StatusBatchEntry> statuses;
  /// Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
  final Map<String, Object?> extra;

  static const Set<String> _knownFields = {'statuses'};

  /// Reads a `StatusBatchReply` from decoded JSON. Fields it does not know go to `extra`. Throws a `FormatException` when a known field has the wrong type.
  factory StatusBatchReply.fromJson(Map<String, Object?> json) {
    return StatusBatchReply(
      statuses: (() { final items = _requiredList(json, 'statuses'); return [for (final item in items) StatusBatchEntry.fromJson(_asObject(item, 'statuses'))]; })(),
      extra: _unknownFields(json, _knownFields),
    );
  }

  /// The JSON form. Fields kept in `extra` are written back.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      ...extra,
      'statuses': [for (final entry in statuses) entry.toJson()],
    };
  }
}

/// The limits and patterns the report schema sets.
abstract final class SchemaLimits {
  /// The pattern `idempotencyKey` must match in a `Report`.
  static const String reportIdempotencyKeyPattern = r'^[A-Za-z0-9._-]{1,128}$';
  /// The pattern `app` must match in a `Report`.
  static const String reportAppPattern = r'^[a-z0-9][a-z0-9-]{0,62}$';
  /// The most characters `appVersion` may have in a `Report`.
  static const int reportAppVersionMaxLength = 64;
  /// The fewest characters `appVersion` may have in a `Report`.
  static const int reportAppVersionMinLength = 1;
  /// The most characters `build` may have in a `Report`.
  static const int reportBuildMaxLength = 64;
  /// The most characters `osVersion` may have in a `Report`.
  static const int reportOsVersionMaxLength = 64;
  /// The most characters `installId` may have in a `Report`.
  static const int reportInstallIdMaxLength = 64;
  /// The most characters `clientVersion` may have in a `Report`.
  static const int reportClientVersionMaxLength = 64;
  /// The pattern `reportedAt` must match in a `Report`.
  static const String reportReportedAtPattern = r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$';
  /// The most characters `note` may have in a `Report`.
  static const int reportNoteMaxLength = 4000;
  /// The most characters `email` may have in a `Report`.
  static const int reportEmailMaxLength = 254;
  /// The most characters `exception` may have in a `Report`.
  static const int reportExceptionMaxLength = 200;
  /// The most characters `stackTrace` may have in a `Report`.
  static const int reportStackTraceMaxLength = 100000;
  /// The most items `screenshots` may hold in a `Report`.
  static const int reportScreenshotsMaxItems = 3;
  /// The most characters `kind` may have in a `ReportItem`.
  static const int reportItemKindMaxLength = 64;
  /// The most characters `id` may have in a `ReportItem`.
  static const int reportItemIdMaxLength = 200;
  /// The most characters `title` may have in a `ReportItem`.
  static const int reportItemTitleMaxLength = 200;
  /// The most characters `name` may have in a `ScreenshotPart`.
  static const int screenshotPartNameMaxLength = 200;
  /// The most characters `mimeType` may have in a `ScreenshotPart`.
  static const int screenshotPartMimeTypeMaxLength = 100;
  /// The pattern `idempotencyKey` must match in a `AttachmentUpload`.
  static const String attachmentUploadIdempotencyKeyPattern = r'^[A-Za-z0-9._-]{1,128}$';
  /// The pattern `reportKey` must match in a `AttachmentUpload`.
  static const String attachmentUploadReportKeyPattern = r'^[A-Za-z0-9._-]{1,128}$';
  /// The pattern `app` must match in a `AttachmentUpload`.
  static const String attachmentUploadAppPattern = r'^[a-z0-9][a-z0-9-]{0,62}$';
  /// The fewest characters `id` may have in a `AcceptedReply`.
  static const int acceptedReplyIdMinLength = 1;
  /// The fewest characters `id` may have in a `StatusBatchQuery`.
  static const int statusBatchQueryIdMinLength = 1;
  /// The most items `reports` may hold in a `StatusBatchRequest`.
  static const int statusBatchRequestReportsMaxItems = 50;
  /// The fewest characters `id` may have in a `StatusBatchEntry`.
  static const int statusBatchEntryIdMinLength = 1;
}

/// The fields of a report that can reach the public issue, taken from the x-public marking in the report schema.
const List<String> reportPublicFields = <String>['app', 'appVersion', 'platform', 'note', 'item'];
