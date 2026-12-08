// dart format off

/// The constants of the protocol: headers, paths, key format, retry and timeout numbers, storage keys and limits.
abstract final class Protocol {
  /// The protocol version this file describes.
  static const int version = 1;
  /// The request header that carries the idempotency key. The server answers a repeat of a key with the id it already gave.
  static const String headersIdempotencyKey = 'Idempotency-Key';
  /// The header that names the media type of a body.
  static const String headersContentType = 'Content-Type';
  /// The header that says a request body is compressed. It is optional.
  static const String headersContentEncoding = 'Content-Encoding';
  /// The reply header that asks a client to wait before trying again. A wait longer than the backoff the client would use on its own wins.
  static const String headersRetryAfter = 'Retry-After';
  /// The media type of every request and reply body.
  static const String mediaTypesJson = 'application/json';
  /// The name of the optional compression. A client applies it when it has been given an encoder.
  static const String encodingsGzip = 'gzip';
  /// Where a client sends a report.
  static const String pathsReports = '/v1/reports';
  /// Where a client sends an attachment.
  static const String pathsAttachments = '/v1/attachments';
  /// Where a client asks how a stored report is getting on. The id is the one the server gave when it accepted the report.
  static const String pathsReportStatus = '/v1/reports/{id}/status';
  /// What every key a client makes starts with.
  static const String idempotencyKeyPrefix = 'ak_';
  /// How many random characters follow the prefix.
  static const int idempotencyKeyRandomLength = 26;
  /// The characters the random part is made from. It leaves out i, l, o and u so a key is easy to read aloud.
  static const String idempotencyKeyAlphabet = '0123456789abcdefghjkmnpqrstvwxyz';
  /// Put after a report's key, then the number of the screenshot, to make that screenshot's key.
  static const String idempotencyKeyScreenshotSuffix = '.s';
  /// Put after a report's key to make the key of its diagnostics.
  static const String idempotencyKeyDiagnosticsSuffix = '.d';
  /// The field of an accepted reply that holds the id.
  static const String acceptedIdField = 'id';
  /// The field of an accepted reply that is true when the server had seen the key before.
  static const String acceptedDuplicateField = 'duplicate';
  /// The field of a refusal that holds the reason. A 4xx is final only when its JSON body has this field as a string.
  static const String refusalField = 'refused';
  /// Statuses that are never a final refusal, even with a JSON body: not found, request timeout, too early and too many requests.
  static const List<int> refusalNeverFinalStatuses = [404, 408, 425, 429];
  /// The wait after a first failure. It doubles with each further failure.
  static const int retryBackoffBaseSeconds = 30;
  /// The longest the wait grows to.
  static const int retryBackoffMaxSeconds = 21600;
  /// How many failures in a row end a send pass.
  static const int retryStopAfterConsecutiveFailures = 2;
  /// How long one send pass may run before it stops.
  static const int retryPassBudgetSeconds = 480;
  /// The request timeout before any allowance for the size of the body.
  static const int timeoutBaseSeconds = 30;
  /// The upload speed the timeout assumes. One second is added for every this many bytes of body.
  static const int timeoutBytesPerSecond = 4096;
  /// The shortest request timeout.
  static const int timeoutMinSeconds = 45;
  /// The longest request timeout.
  static const int timeoutMaxSeconds = 360;
  /// The start of the store key of every item waiting to be sent.
  static const String storageOutboxPrefix = 'audimus.outbox.';
  /// The store key that holds the person's receipts.
  static const String storageReceipts = 'audimus.receipts';
  /// The store key that remembers whether the diagnostics box was ticked last time.
  static const String storageDiagnosticsChoice = 'audimus.prefs.diagnostics';
  /// The store key that holds the choice about sending crash reports automatically.
  static const String storageCrashChoice = 'audimus.prefs.crashChoice';
  /// How many receipts a client keeps, newest first.
  static const int storageReceiptsKeep = 200;
  /// The address of GitHub's new issue page. The repo is owner and name, joined by a slash.
  static const String githubNewIssueUrl = 'https://github.com/{repo}/issues/new';
  /// The query parameter that carries the issue title.
  static const String githubTitleParam = 'title';
  /// The query parameter that carries the issue body.
  static const String githubBodyParam = 'body';
  /// The longest pre-filled link a client builds, in characters. The note is trimmed to fit.
  static const int githubMaxUrlLength = 7500;
  /// What a usable link must start with, in any letter case.
  static const String supportLinkPrefix = 'https://';
  /// What must follow the prefix: a host, an optional port, then an optional path, query or fragment with no whitespace or control character.
  static const String supportLinkRemainderPattern = '^([A-Za-z0-9][A-Za-z0-9.-]*)(:[0-9]{1,5})?([/?#][^\\x00-\\x20\\x7f]*)?\$';
  /// How many lines the log buffer keeps. The oldest go first.
  static const int logCapacity = 400;
  /// The longest a log line may be, in code points, before it is cut.
  static const int logMaxLineLength = 300;
  /// How many of the newest lines are searched for a repeat to merge into.
  static const int logMergeWindow = 8;
  /// The first code point from which every code point is read as an emoji.
  static const int emojiAstralStart = 126976;
  /// The code point that asks for the emoji form of a symbol.
  static const int emojiVariationSelector = 65039;
  /// The code point that joins emoji into one.
  static const int emojiZeroWidthJoiner = 8205;
  /// The code point that ends a keycap emoji.
  static const int emojiKeycapMark = 8419;
  /// The characters that can start a keycap emoji.
  static const String emojiKeycapBases = '0123456789#*';
  /// Pairs of first and last code points of symbols that are an emoji only when a variation selector follows.
  static const List<int> emojiSymbolRanges = [8592, 8703, 8960, 9215, 9312, 9471, 9632, 9727, 9728, 10175, 10496, 10623, 11008, 11263];
  /// Pairs of first and last code points that are an emoji on their own.
  static const List<int> emojiDefaultRanges = [8986, 8987, 9193, 9196, 9200, 9200, 9203, 9203, 9725, 9726, 9748, 9749, 9800, 9811, 9855, 9855, 9875, 9875, 9889, 9889, 9898, 9899, 9917, 9918, 9924, 9925, 9934, 9934, 9940, 9940, 9962, 9962, 9970, 9971, 9973, 9973, 9978, 9978, 9981, 9981, 9989, 9989, 9994, 9995, 10024, 10024, 10060, 10060, 10062, 10062, 10067, 10069, 10071, 10071, 10133, 10135, 10160, 10160, 10175, 10175, 11035, 11036, 11088, 11088, 11093, 11093];
}

/// The constants of the public issue template: the title rules and the text around the note.
abstract final class IssueTemplate {
  /// The version of the issue template.
  static const int version = 1;
  /// What replaces the end of a title or a note that had to be cut.
  static const String ellipsis = '…';
  /// The longest an issue title may be, in code points, ellipsis included.
  static const int titleMaxLength = 80;
  /// The title used when the note has no line to take one from.
  static const String titleFallback = 'Feedback from the app';
  /// The line that names the app, its version and the platform.
  static const String facts = '{app} {appVersion} · {platform}';
  /// Added to the facts line when the note is about an item.
  static const String factsItem = ' · {item}';
  /// The line that carries the report's reference once the server has given one.
  static const String reference = '🔖 {ref}';
  /// What a reference the server gives must look like.
  static const String referencePattern = '^fb_[0-9A-Z]{6,12}\$';
  /// The issue body when there is a reference.
  static const String bodyWithReference = '{note}\n\n{facts}\n\n{reference}';
  /// The issue body when there is no reference yet, as in a pre-filled link.
  static const String bodyWithoutReference = '{note}\n\n{facts}';
}
