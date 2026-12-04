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
    const val LOG_CAPACITY = 400
    const val LOG_MAX_LINE_LENGTH = 300
    const val LOG_MERGE_WINDOW = 8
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
