package audimus.generated

/**
 * The kind of platform an app runs on. An unrecognised value is read as other.
 */
enum class ReportPlatform(val wire: String) {
    /**
     * An Android app.
     */
    ANDROID("android"),
    /**
     * An iOS app.
     */
    IOS("ios"),
    /**
     * A web app in a browser.
     */
    WEB("web"),
    /**
     * A desktop app.
     */
    DESKTOP("desktop"),
    /**
     * Any other platform, and what an unrecognised value is read as.
     */
    OTHER("other");

    companion object {
        /**
         * Reads a wire value. An unrecognised value is read as `OTHER`.
         */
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

/**
 * What sort of report it is.
 */
enum class ReportKind(val wire: String) {
    /**
     * A note the person wrote.
     */
    FEEDBACK("feedback"),
    /**
     * A report about an error that stopped the app. It is never posted as a public issue.
     */
    CRASH("crash"),
    /**
     * A report that carries diagnostics.
     */
    DIAGNOSTICS("diagnostics");

    companion object {
        /**
         * Reads a wire value. An unrecognised value throws an `IllegalArgumentException`.
         */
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

/**
 * Where in the app the feedback sheet was opened from. An unrecognised value is read as other.
 */
enum class EntryPoint(val wire: String) {
    /**
     * Opened from the app's settings.
     */
    SETTINGS("settings"),
    /**
     * Opened from a menu or button.
     */
    MENU("menu"),
    /**
     * Opened after a crash.
     */
    CRASH("crash"),
    /**
     * Opened from an item, so the report is about that item.
     */
    ITEM("item"),
    /**
     * Opened from anywhere else, and what an unrecognised value is read as.
     */
    OTHER("other");

    companion object {
        /**
         * Reads a wire value. An unrecognised value is read as `OTHER`.
         */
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

/**
 * What an attachment holds.
 */
enum class AttachmentKind(val wire: String) {
    /**
     * A screenshot image.
     */
    SCREENSHOT("screenshot"),
    /**
     * A diagnostics object.
     */
    DIAGNOSTICS("diagnostics");

    companion object {
        /**
         * Reads a wire value. An unrecognised value throws an `IllegalArgumentException`.
         */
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

/**
 * How a stored report is getting on, as the server tells it. An unrecognised value is read as unknown.
 */
enum class ReceiptStatus(val wire: String) {
    /**
     * The server has the report and has not published it yet. A client shows it as still being checked.
     */
    QUEUED("queued"),
    /**
     * The server has the report and is holding it back for now. A client shows it as still being checked.
     */
    HELD("held"),
    /**
     * The report is public as an issue, and the reply has its address.
     */
    LIVE("live"),
    /**
     * The change it led to has been released, and the reply names the version.
     */
    SHIPPED("shipped"),
    /**
     * The report was looked at and closed without a change. A client shows it as closed and stops asking about it.
     */
    CLOSED("closed"),
    /**
     * The server does not say, and what an unrecognised value is read as. A client keeps whatever it last showed for the report.
     */
    UNKNOWN("unknown");

    companion object {
        /**
         * Reads a wire value. An unrecognised value is read as `UNKNOWN`.
         */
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

/**
 * The shared core of everything a client sends. Within v1 the schema only grows. A receiver keeps unknown fields and never refuses a report for having them.
 *
 * @property idempotencyKey Chosen once per report on the device. A repeat of the same key is answered with the id already given and stores nothing.
 * @property app The app id. Which repository it maps to is server configuration, never part of the contract.
 * @property appVersion The version of the app that sent the report.
 * @property platform The kind of platform the app was running on.
 * @property kind What sort of report this is. A server never posts a report of kind crash as a public issue.
 * @property reportedAt UTC, whole seconds.
 * @property consent What the person agreed to share with this report.
 * @property schemaVersion The contract version the sender speaks.
 * @property build The app's build number, when it has one.
 * @property osVersion A short description of the operating system or browser version.
 * @property installId A random id made on the device. Never derived from the person.
 * @property clientVersion The client kit that sent the report, as its name and version, such as audimus-dart/0.2.0. It tells a server which kit a report came from and is never shown publicly.
 * @property automatic True when the person did not write this report, so it is an error report sent after they agreed. A server never posts an automatic report as a public issue.
 * @property entryPoint Where in the app the person opened the feedback sheet from.
 * @property note The person's own words. They are posted publicly, unless the report is automatic, is of kind crash or asks to be kept private.
 * @property email An optional address for a reply. Never goes into a public issue.
 * @property item The thing in the app the note is about, when the sheet was opened from one. Only its title, or its id when it has no title, appears in the public issue.
 * @property exception The error type of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused.
 * @property stackTrace The stack trace of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused.
 * @property keepPrivate A request to keep this report off GitHub. A server never posts a report as a public issue when this is true. When it does not trust the device it holds the report instead of ignoring the request, so a request is never turned into a public post. A client sets it true for every automatic report.
 * @property trustedDevice What the app believed about the device when the note was written. Informational: the server decides for itself.
 * @property screenshots Inline screenshots, for senders that make one request. Clients in this kit send each as its own attachment.
 * @property diagnostics Opaque and per app. Only present when the person ticked the box.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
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
    val clientVersion: String? = null,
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

/**
 * The thing in the app that a note is about, such as a lesson, a recipe or a track.
 *
 * @property kind What sort of item it is, in the app's own words.
 * @property id The app's own id for the item.
 * @property title A readable name for the item. It is what the public issue shows when it is present.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class ReportItem(
    val kind: String? = null,
    val id: String? = null,
    val title: String? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * What the person agreed to share. Diagnostics and screenshots are sent only when their box is true.
 *
 * @property diagnostics True when the person ticked the box to include diagnostics.
 * @property screenshot True when the person ticked the box to attach a screenshot.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class ReportConsent(
    val diagnostics: Boolean,
    val screenshot: Boolean,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * One screenshot, as the app made it.
 *
 * @property name A file name for the screenshot.
 * @property mimeType The media type of the image, such as image/jpeg.
 * @property base64 The image bytes, base64 encoded. The decoded image may be at most the screenshot byte limit in the protocol constants.
 * @property width The width of the image in pixels.
 * @property height The height of the image in pixels.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class ScreenshotPart(
    val name: String,
    val mimeType: String,
    val base64: String,
    val width: Int? = null,
    val height: Int? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * A screenshot or diagnostics sent on its own, after the report it belongs to.
 *
 * @property idempotencyKey Chosen once per attachment on the device. A repeat of the same key is answered with the id already given and stores nothing.
 * @property reportKey The idempotency key of the report this belongs to.
 * @property app The app id, the same as in the report this belongs to.
 * @property kind Whether this attachment holds a screenshot or diagnostics.
 * @property schemaVersion The contract version the sender speaks.
 * @property screenshot The screenshot, when the kind is screenshot.
 * @property diagnostics The diagnostics, when the kind is diagnostics. Opaque and per app.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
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

/**
 * The server's answer when it has stored a report or an attachment. A reply counts as accepted only when it is a 2xx whose JSON body has a non-empty string id.
 *
 * @property id The server's id for what it stored.
 * @property duplicate True when the server already had this idempotency key and has answered with the id it gave before.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class AcceptedReply(
    val id: String,
    val duplicate: Boolean = false,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * The server's final no. A 4xx counts as a refusal only when its body is JSON with a string refused field and its status is not one of the statuses the protocol says are never final.
 *
 * @property refused A short reason the server cannot accept it.
 * @property detail More detail for a person or a log. Optional.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class RefusalReply(
    val refused: String,
    val detail: String? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * The server's answer when a client asks how a stored report is getting on.
 *
 * @property status How the report is getting on.
 * @property issueUrl The address of the public issue, once there is one.
 * @property issueNumber The number of the public issue on GitHub.
 * @property shippedIn A version number, with or without a leading v.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class StatusReply(
    val status: ReceiptStatus,
    val issueUrl: String? = null,
    val issueNumber: Int? = null,
    val shippedIn: String? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * One report a client asks about in a batch.
 *
 * @property id The id the server gave when it accepted the report.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class StatusBatchQuery(
    val id: String,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * A client's question about several reports at once.
 *
 * @property reports The reports to ask about, at most the number this field allows.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class StatusBatchRequest(
    val reports: List<StatusBatchQuery>,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * How one report is getting on, inside a batch reply.
 *
 * @property id The id of the report this entry is about.
 * @property status How the report is getting on.
 * @property issueUrl The address of the public issue, once there is one.
 * @property issueNumber The number of the public issue on GitHub.
 * @property shippedIn A version number, with or without a leading v.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class StatusBatchEntry(
    val id: String,
    val status: ReceiptStatus,
    val issueUrl: String? = null,
    val issueNumber: Int? = null,
    val shippedIn: String? = null,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * The server's answer to a batch question. A report the server does not know yet is left out, and the client asks again later.
 *
 * @property statuses One entry for each report the server knows.
 * @property extra Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
 */
data class StatusBatchReply(
    val statuses: List<StatusBatchEntry>,
    val extra: Map<String, Any?> = emptyMap(),
)

/**
 * The limits and patterns the report schema sets.
 */
object SchemaLimits {
    /**
     * The pattern `idempotencyKey` must match in a `Report`.
     */
    const val REPORT_IDEMPOTENCY_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}\$"
    /**
     * The pattern `app` must match in a `Report`.
     */
    const val REPORT_APP_PATTERN = "^[a-z0-9][a-z0-9-]{0,62}\$"
    /**
     * The most characters `appVersion` may have in a `Report`.
     */
    const val REPORT_APP_VERSION_MAX_LENGTH = 64
    /**
     * The fewest characters `appVersion` may have in a `Report`.
     */
    const val REPORT_APP_VERSION_MIN_LENGTH = 1
    /**
     * The most characters `build` may have in a `Report`.
     */
    const val REPORT_BUILD_MAX_LENGTH = 64
    /**
     * The most characters `osVersion` may have in a `Report`.
     */
    const val REPORT_OS_VERSION_MAX_LENGTH = 64
    /**
     * The most characters `installId` may have in a `Report`.
     */
    const val REPORT_INSTALL_ID_MAX_LENGTH = 64
    /**
     * The most characters `clientVersion` may have in a `Report`.
     */
    const val REPORT_CLIENT_VERSION_MAX_LENGTH = 64
    /**
     * The pattern `reportedAt` must match in a `Report`.
     */
    const val REPORT_REPORTED_AT_PATTERN = "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z\$"
    /**
     * The most characters `note` may have in a `Report`.
     */
    const val REPORT_NOTE_MAX_LENGTH = 4000
    /**
     * The most characters `email` may have in a `Report`.
     */
    const val REPORT_EMAIL_MAX_LENGTH = 254
    /**
     * The most characters `exception` may have in a `Report`.
     */
    const val REPORT_EXCEPTION_MAX_LENGTH = 200
    /**
     * The most characters `stackTrace` may have in a `Report`.
     */
    const val REPORT_STACK_TRACE_MAX_LENGTH = 100000
    /**
     * The most items `screenshots` may hold in a `Report`.
     */
    const val REPORT_SCREENSHOTS_MAX_ITEMS = 3
    /**
     * The most characters `kind` may have in a `ReportItem`.
     */
    const val REPORT_ITEM_KIND_MAX_LENGTH = 64
    /**
     * The most characters `id` may have in a `ReportItem`.
     */
    const val REPORT_ITEM_ID_MAX_LENGTH = 200
    /**
     * The most characters `title` may have in a `ReportItem`.
     */
    const val REPORT_ITEM_TITLE_MAX_LENGTH = 200
    /**
     * The most characters `name` may have in a `ScreenshotPart`.
     */
    const val SCREENSHOT_PART_NAME_MAX_LENGTH = 200
    /**
     * The most characters `mimeType` may have in a `ScreenshotPart`.
     */
    const val SCREENSHOT_PART_MIME_TYPE_MAX_LENGTH = 100
    /**
     * The pattern `idempotencyKey` must match in a `AttachmentUpload`.
     */
    const val ATTACHMENT_UPLOAD_IDEMPOTENCY_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}\$"
    /**
     * The pattern `reportKey` must match in a `AttachmentUpload`.
     */
    const val ATTACHMENT_UPLOAD_REPORT_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}\$"
    /**
     * The pattern `app` must match in a `AttachmentUpload`.
     */
    const val ATTACHMENT_UPLOAD_APP_PATTERN = "^[a-z0-9][a-z0-9-]{0,62}\$"
    /**
     * The fewest characters `id` may have in a `AcceptedReply`.
     */
    const val ACCEPTED_REPLY_ID_MIN_LENGTH = 1
    /**
     * The fewest characters `id` may have in a `StatusBatchQuery`.
     */
    const val STATUS_BATCH_QUERY_ID_MIN_LENGTH = 1
    /**
     * The most items `reports` may hold in a `StatusBatchRequest`.
     */
    const val STATUS_BATCH_REQUEST_REPORTS_MAX_ITEMS = 50
    /**
     * The fewest characters `id` may have in a `StatusBatchEntry`.
     */
    const val STATUS_BATCH_ENTRY_ID_MIN_LENGTH = 1
}

/**
 * The fields of a report that can reach the public issue, taken from the x-public marking in the report schema.
 */
val REPORT_PUBLIC_FIELDS: List<String> = listOf("app", "appVersion", "platform", "note", "item")
