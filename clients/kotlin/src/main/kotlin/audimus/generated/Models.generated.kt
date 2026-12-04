package audimus.generated

enum class ReportPlatform(val wire: String) {
    ANDROID("android"),
    IOS("ios"),
    WEB("web"),
    DESKTOP("desktop"),
    OTHER("other");

    companion object {
        fun fromWire(value: String): ReportPlatform {
            for (candidate in values()) {
                if (candidate.wire == value) {
                    return candidate
                }
            }
            return OTHER
        }
    }
}

enum class ReportKind(val wire: String) {
    FEEDBACK("feedback"),
    CRASH("crash"),
    DIAGNOSTICS("diagnostics");

    companion object {
        fun fromWire(value: String): ReportKind {
            for (candidate in values()) {
                if (candidate.wire == value) {
                    return candidate
                }
            }
            throw IllegalArgumentException("Unknown ReportKind value: " + value)
        }
    }
}

enum class EntryPoint(val wire: String) {
    SETTINGS("settings"),
    MENU("menu"),
    CRASH("crash"),
    ITEM("item"),
    OTHER("other");

    companion object {
        fun fromWire(value: String): EntryPoint {
            for (candidate in values()) {
                if (candidate.wire == value) {
                    return candidate
                }
            }
            return OTHER
        }
    }
}

enum class AttachmentKind(val wire: String) {
    SCREENSHOT("screenshot"),
    DIAGNOSTICS("diagnostics");

    companion object {
        fun fromWire(value: String): AttachmentKind {
            for (candidate in values()) {
                if (candidate.wire == value) {
                    return candidate
                }
            }
            throw IllegalArgumentException("Unknown AttachmentKind value: " + value)
        }
    }
}

enum class ReceiptStatus(val wire: String) {
    QUEUED("queued"),
    HELD("held"),
    LIVE("live"),
    SHIPPED("shipped"),
    UNKNOWN("unknown");

    companion object {
        fun fromWire(value: String): ReceiptStatus {
            for (candidate in values()) {
                if (candidate.wire == value) {
                    return candidate
                }
            }
            return UNKNOWN
        }
    }
}

data class Report(
    val idempotencyKey: String,
    val app: String,
    val appVersion: String,
    val platform: ReportPlatform,
    val kind: ReportKind,
    val reportedAt: String,
    val consent: ReportConsent,
    val schemaVersion: Int = 1,
    val build: String? = null,
    val osVersion: String? = null,
    val installId: String? = null,
    val automatic: Boolean = false,
    val entryPoint: EntryPoint? = null,
    val note: String? = null,
    val email: String? = null,
    val item: ReportItem? = null,
    val exception: String? = null,
    val stackTrace: String? = null,
    val keepPrivate: Boolean = false,
    val trustedDevice: Boolean = false,
    val screenshots: List<ScreenshotPart>? = null,
    val diagnostics: Map<String, Any?>? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

data class ReportItem(
    val kind: String? = null,
    val id: String? = null,
    val title: String? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

data class ReportConsent(
    val diagnostics: Boolean,
    val screenshot: Boolean,
    val extra: Map<String, Any?> = emptyMap(),
)

data class ScreenshotPart(
    val name: String,
    val mimeType: String,
    val base64: String,
    val width: Int? = null,
    val height: Int? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

data class AttachmentUpload(
    val idempotencyKey: String,
    val reportKey: String,
    val app: String,
    val kind: AttachmentKind,
    val schemaVersion: Int = 1,
    val screenshot: ScreenshotPart? = null,
    val diagnostics: Map<String, Any?>? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

data class AcceptedReply(
    val id: String,
    val duplicate: Boolean = false,
    val extra: Map<String, Any?> = emptyMap(),
)

data class RefusalReply(
    val refused: String,
    val detail: String? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

data class StatusReply(
    val status: ReceiptStatus,
    val issueUrl: String? = null,
    val issueNumber: Int? = null,
    val shippedIn: String? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

object SchemaLimits {
    const val REPORT_IDEMPOTENCY_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}\$"
    const val REPORT_APP_PATTERN = "^[a-z0-9][a-z0-9-]{0,62}\$"
    const val REPORT_APP_VERSION_MAX_LENGTH = 64
    const val REPORT_APP_VERSION_MIN_LENGTH = 1
    const val REPORT_BUILD_MAX_LENGTH = 64
    const val REPORT_OS_VERSION_MAX_LENGTH = 64
    const val REPORT_INSTALL_ID_MAX_LENGTH = 64
    const val REPORT_REPORTED_AT_PATTERN = "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z\$"
    const val REPORT_NOTE_MAX_LENGTH = 4000
    const val REPORT_EMAIL_MAX_LENGTH = 254
    const val REPORT_EXCEPTION_MAX_LENGTH = 200
    const val REPORT_STACK_TRACE_MAX_LENGTH = 100000
    const val REPORT_SCREENSHOTS_MAX_ITEMS = 3
    const val REPORT_ITEM_KIND_MAX_LENGTH = 64
    const val REPORT_ITEM_ID_MAX_LENGTH = 200
    const val REPORT_ITEM_TITLE_MAX_LENGTH = 200
    const val SCREENSHOT_PART_NAME_MAX_LENGTH = 200
    const val SCREENSHOT_PART_MIME_TYPE_MAX_LENGTH = 100
    const val ATTACHMENT_UPLOAD_IDEMPOTENCY_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}\$"
    const val ATTACHMENT_UPLOAD_REPORT_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}\$"
    const val ATTACHMENT_UPLOAD_APP_PATTERN = "^[a-z0-9][a-z0-9-]{0,62}\$"
    const val ACCEPTED_REPLY_ID_MIN_LENGTH = 1
}
