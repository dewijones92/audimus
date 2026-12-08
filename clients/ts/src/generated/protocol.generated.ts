/**
 * The constants of the protocol: headers, paths, key format, retry and timeout numbers, storage keys and limits.
 */
export const protocol = {
  /**
   * The protocol version this file describes.
   */
  version: 1,
  /**
   * The request header that carries the idempotency key. The server answers a repeat of a key with the id it already gave.
   */
  headersIdempotencyKey: "Idempotency-Key",
  /**
   * The header that names the media type of a body.
   */
  headersContentType: "Content-Type",
  /**
   * The header that says a request body is compressed. It is optional.
   */
  headersContentEncoding: "Content-Encoding",
  /**
   * The reply header that asks a client to wait before trying again. A client reads it only on a 5xx or on a 404, 408, 425 or 429, and only as a whole number of seconds. It ignores an HTTP date, caps the wait at the longest backoff, and uses it only when it is longer than the backoff the client would use on its own.
   */
  headersRetryAfter: "Retry-After",
  /**
   * The media type of every request and reply body.
   */
  mediaTypesJson: "application/json",
  /**
   * The name of the optional compression. A client applies it when it has been given an encoder.
   */
  encodingsGzip: "gzip",
  /**
   * Where a client sends a report.
   */
  pathsReports: "/v1/reports",
  /**
   * Where a client sends an attachment.
   */
  pathsAttachments: "/v1/attachments",
  /**
   * Where a client asks how a stored report is getting on. The id is the one the server gave when it accepted the report.
   */
  pathsReportStatus: "/v1/reports/{id}/status",
  /**
   * Where a client asks how several stored reports are getting on in one request. A server that does not offer it answers 404, and the client asks about each report on its own instead.
   */
  pathsStatusBatch: "/v1/status",
  /**
   * The largest screenshot a client sends, counted as image bytes before base64. A client refuses a bigger one when the note is saved, and a server may refuse it too.
   */
  limitsScreenshotMaxBytes: 2097152,
  /**
   * The largest diagnostics object a client sends, counted as the bytes of its canonical JSON. A client refuses a bigger one when the note is saved.
   */
  limitsDiagnosticsMaxBytes: 65536,
  /**
   * The largest request body a server accepts, as it arrives and before any decompression. A server refuses a bigger one with a 413 and a JSON refusal.
   */
  limitsRequestMaxBytes: 4194304,
  /**
   * The largest a request body may be once decompressed. A server refuses a bigger one with a 413 and a JSON refusal.
   */
  limitsDecompressedMaxBytes: 16777216,
  /**
   * The prefix a client also accepts, in place of https, but only for a development host.
   */
  endpointDevPrefix: "http://",
  /**
   * The hosts, separated by commas, that may be reached over plain http for development.
   */
  endpointDevHosts: "localhost,127.0.0.1",
  /**
   * What must follow the scheme of an endpoint: a host, an optional port, then an optional path with no whitespace, control character, query or fragment. Group 1 is the host and group 3 the port.
   */
  endpointRemainderPattern: "^([A-Za-z0-9][A-Za-z0-9.-]*)(:([0-9]{1,5}))?(/[^\\x00-\\x20\\x7f?#]*)?$",
  /**
   * The lowest port an endpoint may name.
   */
  endpointPortMin: 1,
  /**
   * The highest port an endpoint may name.
   */
  endpointPortMax: 65535,
  /**
   * The largest whole number, in either direction, that canonical JSON writes. A larger one is an error, because not every language keeps it exactly.
   */
  canonicalJsonMaxSafeInteger: 9007199254740991,
  /**
   * A number at or above ten to the power of this is written with an exponent, such as 1e+21, and a smaller one in full digits.
   */
  canonicalJsonLargeExponent: 21,
  /**
   * A number below ten to the power of this is written with an exponent, such as 1e-7, and a larger one as a plain decimal.
   */
  canonicalJsonSmallExponent: -6,
  /**
   * What every key a client makes starts with.
   */
  idempotencyKeyPrefix: "ak_",
  /**
   * How many random characters follow the prefix.
   */
  idempotencyKeyRandomLength: 26,
  /**
   * The characters the random part is made from. It leaves out i, l, o and u so a key is easy to read aloud.
   */
  idempotencyKeyAlphabet: "0123456789abcdefghjkmnpqrstvwxyz",
  /**
   * Put after a report's key, then the number of the screenshot, to make that screenshot's key.
   */
  idempotencyKeyScreenshotSuffix: ".s",
  /**
   * Put after a report's key to make the key of its diagnostics.
   */
  idempotencyKeyDiagnosticsSuffix: ".d",
  /**
   * The field of an accepted reply that holds the id.
   */
  acceptedIdField: "id",
  /**
   * The field of an accepted reply that is true when the server had seen the key before.
   */
  acceptedDuplicateField: "duplicate",
  /**
   * The field of a refusal that holds the reason. A 4xx is final only when its JSON body has this field as a string.
   */
  refusalField: "refused",
  /**
   * Statuses that are never a final refusal, even with a JSON body: not found, request timeout, too early and too many requests.
   */
  refusalNeverFinalStatuses: [404, 408, 425, 429],
  /**
   * How many characters of a refusal's reason a client keeps beside the note it refused, so a long or hostile reason cannot fill the store.
   */
  refusalStoredReasonMaxLength: 500,
  /**
   * The wait after a first failure. It doubles with each further failure.
   */
  retryBackoffBaseSeconds: 30,
  /**
   * The longest the wait grows to.
   */
  retryBackoffMaxSeconds: 21600,
  /**
   * How many failures in a row end a send pass.
   */
  retryStopAfterConsecutiveFailures: 2,
  /**
   * How long one send pass may run before it stops.
   */
  retryPassBudgetSeconds: 480,
  /**
   * The request timeout before any allowance for the size of the body.
   */
  timeoutBaseSeconds: 30,
  /**
   * The upload speed the timeout assumes. One second is added for every this many bytes of body.
   */
  timeoutBytesPerSecond: 4096,
  /**
   * The shortest request timeout.
   */
  timeoutMinSeconds: 45,
  /**
   * The longest request timeout.
   */
  timeoutMaxSeconds: 360,
  /**
   * The store key that holds the version of the layout the other keys follow.
   */
  storageLayoutKey: "audimus.layout",
  /**
   * The layout this version of the protocol writes. A store without the marker, or with an older one, is migrated and then marked.
   */
  storageLayoutVersion: 2,
  /**
   * The start of the store key of the details of every item waiting to be sent. The details are small and are rewritten after each failed try.
   */
  storageEntryPrefix: "audimus.entry.",
  /**
   * The start of the store key of the request body of every item waiting to be sent. A body is written once and never rewritten.
   */
  storageBodyPrefix: "audimus.body.",
  /**
   * The start of the store key of each of the person's receipts. Each receipt has a key of its own, so two writers never overwrite each other's.
   */
  storageReceiptPrefix: "audimus.receipt.",
  /**
   * The start of the store key of every item waiting to be sent in layout 1, which kept each whole item under one key. It is read once to migrate and then deleted.
   */
  storageOutboxPrefix: "audimus.outbox.",
  /**
   * The store key that held every receipt as one list in layout 1. It is read once to migrate and then deleted.
   */
  storageReceipts: "audimus.receipts",
  /**
   * The store key that remembers whether the diagnostics box was ticked last time.
   */
  storageDiagnosticsChoice: "audimus.prefs.diagnostics",
  /**
   * The store key that holds the choice about sending crash reports automatically.
   */
  storageCrashChoice: "audimus.prefs.crashChoice",
  /**
   * How many receipts a client keeps, newest first.
   */
  storageReceiptsKeep: 200,
  /**
   * The address of GitHub's new issue page. The repo is owner and name, joined by a slash.
   */
  githubNewIssueUrl: "https://github.com/{repo}/issues/new",
  /**
   * The query parameter that carries the issue title.
   */
  githubTitleParam: "title",
  /**
   * The query parameter that carries the issue body.
   */
  githubBodyParam: "body",
  /**
   * The longest pre-filled link a client builds, in characters. The note is trimmed to fit.
   */
  githubMaxUrlLength: 7500,
  /**
   * What a usable link must start with, in any letter case.
   */
  supportLinkPrefix: "https://",
  /**
   * What must follow the prefix: a host, an optional port, then an optional path, query or fragment with no whitespace or control character.
   */
  supportLinkRemainderPattern: "^([A-Za-z0-9][A-Za-z0-9.-]*)(:[0-9]{1,5})?([/?#][^\\x00-\\x20\\x7f]*)?$",
  /**
   * How many lines the log buffer keeps. The oldest go first.
   */
  logCapacity: 400,
  /**
   * The longest a log line may be, in code points, before it is cut.
   */
  logMaxLineLength: 300,
  /**
   * How many of the newest lines are searched for a repeat to merge into.
   */
  logMergeWindow: 8,
  /**
   * The first code point from which every code point is read as an emoji.
   */
  emojiAstralStart: 126976,
  /**
   * The code point that asks for the emoji form of a symbol.
   */
  emojiVariationSelector: 65039,
  /**
   * The code point that joins emoji into one.
   */
  emojiZeroWidthJoiner: 8205,
  /**
   * The code point that ends a keycap emoji.
   */
  emojiKeycapMark: 8419,
  /**
   * The characters that can start a keycap emoji.
   */
  emojiKeycapBases: "0123456789#*",
  /**
   * Pairs of first and last code points of symbols that are an emoji only when a variation selector follows.
   */
  emojiSymbolRanges: [8592, 8703, 8960, 9215, 9312, 9471, 9632, 9727, 9728, 10175, 10496, 10623, 11008, 11263],
  /**
   * Pairs of first and last code points that are an emoji on their own.
   */
  emojiDefaultRanges: [8986, 8987, 9193, 9196, 9200, 9200, 9203, 9203, 9725, 9726, 9748, 9749, 9800, 9811, 9855, 9855, 9875, 9875, 9889, 9889, 9898, 9899, 9917, 9918, 9924, 9925, 9934, 9934, 9940, 9940, 9962, 9962, 9970, 9971, 9973, 9973, 9978, 9978, 9981, 9981, 9989, 9989, 9994, 9995, 10024, 10024, 10060, 10060, 10062, 10062, 10067, 10069, 10071, 10071, 10133, 10135, 10160, 10160, 10175, 10175, 11035, 11036, 11088, 11088, 11093, 11093],
} as const;

/**
 * The constants of the public issue template: the title rules and the text around the note.
 */
export const issueTemplate = {
  /**
   * The version of the issue template.
   */
  version: 1,
  /**
   * What replaces the end of a title or a note that had to be cut.
   */
  ellipsis: "…",
  /**
   * The longest an issue title may be, in code points, ellipsis included.
   */
  titleMaxLength: 80,
  /**
   * The title used when the note has no line to take one from.
   */
  titleFallback: "Feedback from the app",
  /**
   * The line that names the app, its version and the platform.
   */
  facts: "{app} {appVersion} · {platform}",
  /**
   * Added to the facts line when the note is about an item.
   */
  factsItem: " · {item}",
  /**
   * The line that carries the report's reference once the server has given one.
   */
  reference: "🔖 {ref}",
  /**
   * What a reference the server gives must look like.
   */
  referencePattern: "^fb_[0-9A-Z]{6,12}$",
  /**
   * The issue body when there is a reference.
   */
  bodyWithReference: "{note}\n\n{facts}\n\n{reference}",
  /**
   * The issue body when there is no reference yet, as in a pre-filled link.
   */
  bodyWithoutReference: "{note}\n\n{facts}",
} as const;
