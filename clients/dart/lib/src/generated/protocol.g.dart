// dart format off

abstract final class Protocol {
  static const int version = 1;
  static const String headersIdempotencyKey = 'Idempotency-Key';
  static const String headersContentType = 'Content-Type';
  static const String headersContentEncoding = 'Content-Encoding';
  static const String headersRetryAfter = 'Retry-After';
  static const String mediaTypesJson = 'application/json';
  static const String encodingsGzip = 'gzip';
  static const String pathsReports = '/v1/reports';
  static const String pathsAttachments = '/v1/attachments';
  static const String pathsReportStatus = '/v1/reports/{id}/status';
  static const String idempotencyKeyPrefix = 'ak_';
  static const int idempotencyKeyRandomLength = 26;
  static const String idempotencyKeyAlphabet = '0123456789abcdefghjkmnpqrstvwxyz';
  static const String idempotencyKeyScreenshotSuffix = '.s';
  static const String idempotencyKeyDiagnosticsSuffix = '.d';
  static const String acceptedIdField = 'id';
  static const String acceptedDuplicateField = 'duplicate';
  static const String refusalField = 'refused';
  static const List<int> refusalNeverFinalStatuses = [404, 408, 425, 429];
  static const int retryBackoffBaseSeconds = 30;
  static const int retryBackoffMaxSeconds = 21600;
  static const int retryStopAfterConsecutiveFailures = 2;
  static const int retryPassBudgetSeconds = 480;
  static const int timeoutBaseSeconds = 30;
  static const int timeoutBytesPerSecond = 4096;
  static const int timeoutMinSeconds = 45;
  static const int timeoutMaxSeconds = 360;
  static const String storageOutboxPrefix = 'audimus.outbox.';
  static const String storageReceipts = 'audimus.receipts';
  static const String storageDiagnosticsChoice = 'audimus.prefs.diagnostics';
  static const String storageCrashChoice = 'audimus.prefs.crashChoice';
  static const int storageReceiptsKeep = 200;
  static const String githubNewIssueUrl = 'https://github.com/{repo}/issues/new';
  static const String githubTitleParam = 'title';
  static const String githubBodyParam = 'body';
  static const int githubMaxUrlLength = 7500;
  static const String supportLinkPrefix = 'https://';
  static const String supportLinkRemainderPattern = '^([A-Za-z0-9][A-Za-z0-9.-]*)(:[0-9]{1,5})?([/?#][^\\x00-\\x20\\x7f]*)?\$';
  static const int logCapacity = 400;
  static const int logMaxLineLength = 300;
  static const int logMergeWindow = 8;
  static const int emojiAstralStart = 126976;
  static const int emojiVariationSelector = 65039;
  static const int emojiZeroWidthJoiner = 8205;
  static const int emojiKeycapMark = 8419;
  static const String emojiKeycapBases = '0123456789#*';
  static const List<int> emojiSymbolRanges = [8592, 8703, 8960, 9215, 9312, 9471, 9632, 9727, 9728, 10175, 10496, 10623, 11008, 11263];
  static const List<int> emojiDefaultRanges = [8986, 8987, 9193, 9196, 9200, 9200, 9203, 9203, 9725, 9726, 9748, 9749, 9800, 9811, 9855, 9855, 9875, 9875, 9889, 9889, 9898, 9899, 9917, 9918, 9924, 9925, 9934, 9934, 9940, 9940, 9962, 9962, 9970, 9971, 9973, 9973, 9978, 9978, 9981, 9981, 9989, 9989, 9994, 9995, 10024, 10024, 10060, 10060, 10062, 10062, 10067, 10069, 10071, 10071, 10133, 10135, 10160, 10160, 10175, 10175, 11035, 11036, 11088, 11088, 11093, 11093];
}

abstract final class IssueTemplate {
  static const int version = 1;
  static const String ellipsis = '…';
  static const int titleMaxLength = 80;
  static const String titleFallback = 'Feedback from the app';
  static const String facts = '{app} {appVersion} · {platform}';
  static const String factsItem = ' · {item}';
  static const String reference = '🔖 {ref}';
  static const String referencePattern = '^fb_[0-9A-Z]{6,12}\$';
  static const String bodyWithReference = '{note}\n\n{facts}\n\n{reference}';
  static const String bodyWithoutReference = '{note}\n\n{facts}';
}
