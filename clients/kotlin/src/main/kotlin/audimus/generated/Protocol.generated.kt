package audimus.generated

object Protocol {
    const val VERSION = 1
    const val HEADERS_IDEMPOTENCY_KEY = "Idempotency-Key"
    const val HEADERS_CONTENT_TYPE = "Content-Type"
    const val HEADERS_CONTENT_ENCODING = "Content-Encoding"
    const val HEADERS_RETRY_AFTER = "Retry-After"
    const val MEDIA_TYPES_JSON = "application/json"
    const val ENCODINGS_GZIP = "gzip"
    const val PATHS_REPORTS = "/v1/reports"
    const val PATHS_ATTACHMENTS = "/v1/attachments"
    const val PATHS_REPORT_STATUS = "/v1/reports/{id}/status"
    const val IDEMPOTENCY_KEY_PREFIX = "ak_"
    const val IDEMPOTENCY_KEY_RANDOM_LENGTH = 26
    const val IDEMPOTENCY_KEY_ALPHABET = "0123456789abcdefghjkmnpqrstvwxyz"
    const val IDEMPOTENCY_KEY_SCREENSHOT_SUFFIX = ".s"
    const val IDEMPOTENCY_KEY_DIAGNOSTICS_SUFFIX = ".d"
    const val ACCEPTED_ID_FIELD = "id"
    const val ACCEPTED_DUPLICATE_FIELD = "duplicate"
    const val REFUSAL_FIELD = "refused"
    val REFUSAL_NEVER_FINAL_STATUSES = listOf(404, 408, 425, 429)
    const val RETRY_BACKOFF_BASE_SECONDS = 30
    const val RETRY_BACKOFF_MAX_SECONDS = 21600
    const val RETRY_STOP_AFTER_CONSECUTIVE_FAILURES = 2
    const val RETRY_PASS_BUDGET_SECONDS = 480
    const val TIMEOUT_BASE_SECONDS = 30
    const val TIMEOUT_BYTES_PER_SECOND = 4096
    const val TIMEOUT_MIN_SECONDS = 45
    const val TIMEOUT_MAX_SECONDS = 360
    const val STORAGE_OUTBOX_PREFIX = "audimus.outbox."
    const val STORAGE_RECEIPTS = "audimus.receipts"
    const val STORAGE_DIAGNOSTICS_CHOICE = "audimus.prefs.diagnostics"
    const val STORAGE_CRASH_CHOICE = "audimus.prefs.crashChoice"
    const val STORAGE_RECEIPTS_KEEP = 200
    const val GITHUB_NEW_ISSUE_URL = "https://github.com/{repo}/issues/new"
    const val GITHUB_TITLE_PARAM = "title"
    const val GITHUB_BODY_PARAM = "body"
    const val GITHUB_MAX_URL_LENGTH = 7500
    const val SUPPORT_LINK_PREFIX = "https://"
    const val SUPPORT_LINK_REMAINDER_PATTERN = "^([A-Za-z0-9][A-Za-z0-9.-]*)(:[0-9]{1,5})?([/?#][^\\x00-\\x20\\x7f]*)?\$"
    const val LOG_CAPACITY = 400
    const val LOG_MAX_LINE_LENGTH = 300
    const val LOG_MERGE_WINDOW = 8
    const val EMOJI_ASTRAL_START = 126976
    const val EMOJI_VARIATION_SELECTOR = 65039
    const val EMOJI_ZERO_WIDTH_JOINER = 8205
    const val EMOJI_KEYCAP_MARK = 8419
    const val EMOJI_KEYCAP_BASES = "0123456789#*"
    val EMOJI_SYMBOL_RANGES = listOf(8592, 8703, 8960, 9215, 9312, 9471, 9632, 9727, 9728, 10175, 10496, 10623, 11008, 11263)
    val EMOJI_DEFAULT_RANGES = listOf(8986, 8987, 9193, 9196, 9200, 9200, 9203, 9203, 9725, 9726, 9748, 9749, 9800, 9811, 9855, 9855, 9875, 9875, 9889, 9889, 9898, 9899, 9917, 9918, 9924, 9925, 9934, 9934, 9940, 9940, 9962, 9962, 9970, 9971, 9973, 9973, 9978, 9978, 9981, 9981, 9989, 9989, 9994, 9995, 10024, 10024, 10060, 10060, 10062, 10062, 10067, 10069, 10071, 10071, 10133, 10135, 10160, 10160, 10175, 10175, 11035, 11036, 11088, 11088, 11093, 11093)
}

object IssueTemplate {
    const val VERSION = 1
    const val ELLIPSIS = "…"
    const val TITLE_MAX_LENGTH = 80
    const val TITLE_FALLBACK = "Feedback from the app"
    const val FACTS = "{app} {appVersion} · {platform}"
    const val FACTS_ITEM = " · {item}"
    const val REFERENCE = "🔖 {ref}"
    const val REFERENCE_PATTERN = "^fb_[0-9A-Z]{6,12}\$"
    const val BODY_WITH_REFERENCE = "{note}\n\n{facts}\n\n{reference}"
    const val BODY_WITHOUT_REFERENCE = "{note}\n\n{facts}"
}
