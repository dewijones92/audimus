package audimus.generated

/**
 * The constants of the protocol: headers, paths, key format, retry and timeout numbers, storage keys and limits.
 */
object Protocol {
    /**
     * The protocol version this file describes.
     */
    const val VERSION = 1
    /**
     * The request header that carries the idempotency key. The server answers a repeat of a key with the id it already gave.
     */
    const val HEADERS_IDEMPOTENCY_KEY = "Idempotency-Key"
    /**
     * The header that names the media type of a body.
     */
    const val HEADERS_CONTENT_TYPE = "Content-Type"
    /**
     * The header that says a request body is compressed. It is optional.
     */
    const val HEADERS_CONTENT_ENCODING = "Content-Encoding"
    /**
     * The reply header that asks a client to wait before trying again. A wait longer than the backoff the client would use on its own wins.
     */
    const val HEADERS_RETRY_AFTER = "Retry-After"
    /**
     * The media type of every request and reply body.
     */
    const val MEDIA_TYPES_JSON = "application/json"
    /**
     * The name of the optional compression. A client applies it when it has been given an encoder.
     */
    const val ENCODINGS_GZIP = "gzip"
    /**
     * Where a client sends a report.
     */
    const val PATHS_REPORTS = "/v1/reports"
    /**
     * Where a client sends an attachment.
     */
    const val PATHS_ATTACHMENTS = "/v1/attachments"
    /**
     * Where a client asks how a stored report is getting on. The id is the one the server gave when it accepted the report.
     */
    const val PATHS_REPORT_STATUS = "/v1/reports/{id}/status"
    /**
     * What every key a client makes starts with.
     */
    const val IDEMPOTENCY_KEY_PREFIX = "ak_"
    /**
     * How many random characters follow the prefix.
     */
    const val IDEMPOTENCY_KEY_RANDOM_LENGTH = 26
    /**
     * The characters the random part is made from. It leaves out i, l, o and u so a key is easy to read aloud.
     */
    const val IDEMPOTENCY_KEY_ALPHABET = "0123456789abcdefghjkmnpqrstvwxyz"
    /**
     * Put after a report's key, then the number of the screenshot, to make that screenshot's key.
     */
    const val IDEMPOTENCY_KEY_SCREENSHOT_SUFFIX = ".s"
    /**
     * Put after a report's key to make the key of its diagnostics.
     */
    const val IDEMPOTENCY_KEY_DIAGNOSTICS_SUFFIX = ".d"
    /**
     * The field of an accepted reply that holds the id.
     */
    const val ACCEPTED_ID_FIELD = "id"
    /**
     * The field of an accepted reply that is true when the server had seen the key before.
     */
    const val ACCEPTED_DUPLICATE_FIELD = "duplicate"
    /**
     * The field of a refusal that holds the reason. A 4xx is final only when its JSON body has this field as a string.
     */
    const val REFUSAL_FIELD = "refused"
    /**
     * Statuses that are never a final refusal, even with a JSON body: not found, request timeout, too early and too many requests.
     */
    val REFUSAL_NEVER_FINAL_STATUSES = listOf(404, 408, 425, 429)
    /**
     * The wait after a first failure. It doubles with each further failure.
     */
    const val RETRY_BACKOFF_BASE_SECONDS = 30
    /**
     * The longest the wait grows to.
     */
    const val RETRY_BACKOFF_MAX_SECONDS = 21600
    /**
     * How many failures in a row end a send pass.
     */
    const val RETRY_STOP_AFTER_CONSECUTIVE_FAILURES = 2
    /**
     * How long one send pass may run before it stops.
     */
    const val RETRY_PASS_BUDGET_SECONDS = 480
    /**
     * The request timeout before any allowance for the size of the body.
     */
    const val TIMEOUT_BASE_SECONDS = 30
    /**
     * The upload speed the timeout assumes. One second is added for every this many bytes of body.
     */
    const val TIMEOUT_BYTES_PER_SECOND = 4096
    /**
     * The shortest request timeout.
     */
    const val TIMEOUT_MIN_SECONDS = 45
    /**
     * The longest request timeout.
     */
    const val TIMEOUT_MAX_SECONDS = 360
    /**
     * The start of the store key of every item waiting to be sent.
     */
    const val STORAGE_OUTBOX_PREFIX = "audimus.outbox."
    /**
     * The store key that holds the person's receipts.
     */
    const val STORAGE_RECEIPTS = "audimus.receipts"
    /**
     * The store key that remembers whether the diagnostics box was ticked last time.
     */
    const val STORAGE_DIAGNOSTICS_CHOICE = "audimus.prefs.diagnostics"
    /**
     * The store key that holds the choice about sending crash reports automatically.
     */
    const val STORAGE_CRASH_CHOICE = "audimus.prefs.crashChoice"
    /**
     * How many receipts a client keeps, newest first.
     */
    const val STORAGE_RECEIPTS_KEEP = 200
    /**
     * The address of GitHub's new issue page. The repo is owner and name, joined by a slash.
     */
    const val GITHUB_NEW_ISSUE_URL = "https://github.com/{repo}/issues/new"
    /**
     * The query parameter that carries the issue title.
     */
    const val GITHUB_TITLE_PARAM = "title"
    /**
     * The query parameter that carries the issue body.
     */
    const val GITHUB_BODY_PARAM = "body"
    /**
     * The longest pre-filled link a client builds, in characters. The note is trimmed to fit.
     */
    const val GITHUB_MAX_URL_LENGTH = 7500
    /**
     * What a usable link must start with, in any letter case.
     */
    const val SUPPORT_LINK_PREFIX = "https://"
    /**
     * What must follow the prefix: a host, an optional port, then an optional path, query or fragment with no whitespace or control character.
     */
    const val SUPPORT_LINK_REMAINDER_PATTERN = "^([A-Za-z0-9][A-Za-z0-9.-]*)(:[0-9]{1,5})?([/?#][^\\x00-\\x20\\x7f]*)?\$"
    /**
     * How many lines the log buffer keeps. The oldest go first.
     */
    const val LOG_CAPACITY = 400
    /**
     * The longest a log line may be, in code points, before it is cut.
     */
    const val LOG_MAX_LINE_LENGTH = 300
    /**
     * How many of the newest lines are searched for a repeat to merge into.
     */
    const val LOG_MERGE_WINDOW = 8
    /**
     * The first code point from which every code point is read as an emoji.
     */
    const val EMOJI_ASTRAL_START = 126976
    /**
     * The code point that asks for the emoji form of a symbol.
     */
    const val EMOJI_VARIATION_SELECTOR = 65039
    /**
     * The code point that joins emoji into one.
     */
    const val EMOJI_ZERO_WIDTH_JOINER = 8205
    /**
     * The code point that ends a keycap emoji.
     */
    const val EMOJI_KEYCAP_MARK = 8419
    /**
     * The characters that can start a keycap emoji.
     */
    const val EMOJI_KEYCAP_BASES = "0123456789#*"
    /**
     * Pairs of first and last code points of symbols that are an emoji only when a variation selector follows.
     */
    val EMOJI_SYMBOL_RANGES = listOf(8592, 8703, 8960, 9215, 9312, 9471, 9632, 9727, 9728, 10175, 10496, 10623, 11008, 11263)
    /**
     * Pairs of first and last code points that are an emoji on their own.
     */
    val EMOJI_DEFAULT_RANGES = listOf(8986, 8987, 9193, 9196, 9200, 9200, 9203, 9203, 9725, 9726, 9748, 9749, 9800, 9811, 9855, 9855, 9875, 9875, 9889, 9889, 9898, 9899, 9917, 9918, 9924, 9925, 9934, 9934, 9940, 9940, 9962, 9962, 9970, 9971, 9973, 9973, 9978, 9978, 9981, 9981, 9989, 9989, 9994, 9995, 10024, 10024, 10060, 10060, 10062, 10062, 10067, 10069, 10071, 10071, 10133, 10135, 10160, 10160, 10175, 10175, 11035, 11036, 11088, 11088, 11093, 11093)
}

/**
 * The constants of the public issue template: the title rules and the text around the note.
 */
object IssueTemplate {
    /**
     * The version of the issue template.
     */
    const val VERSION = 1
    /**
     * What replaces the end of a title or a note that had to be cut.
     */
    const val ELLIPSIS = "…"
    /**
     * The longest an issue title may be, in code points, ellipsis included.
     */
    const val TITLE_MAX_LENGTH = 80
    /**
     * The title used when the note has no line to take one from.
     */
    const val TITLE_FALLBACK = "Feedback from the app"
    /**
     * The line that names the app, its version and the platform.
     */
    const val FACTS = "{app} {appVersion} · {platform}"
    /**
     * Added to the facts line when the note is about an item.
     */
    const val FACTS_ITEM = " · {item}"
    /**
     * The line that carries the report's reference once the server has given one.
     */
    const val REFERENCE = "🔖 {ref}"
    /**
     * What a reference the server gives must look like.
     */
    const val REFERENCE_PATTERN = "^fb_[0-9A-Z]{6,12}\$"
    /**
     * The issue body when there is a reference.
     */
    const val BODY_WITH_REFERENCE = "{note}\n\n{facts}\n\n{reference}"
    /**
     * The issue body when there is no reference yet, as in a pre-filled link.
     */
    const val BODY_WITHOUT_REFERENCE = "{note}\n\n{facts}"
}
