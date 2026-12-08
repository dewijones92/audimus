/**
 * Every value of `ReportPlatform`.
 */
export const reportPlatformValues = ["android", "ios", "web", "desktop", "other"] as const;
/**
 * The kind of platform an app runs on. An unrecognised value is read as other.
 *
 * - `android`: An Android app.
 * - `ios`: An iOS app.
 * - `web`: A web app in a browser.
 * - `desktop`: A desktop app.
 * - `other`: Any other platform, and what an unrecognised value is read as.
 */
export type ReportPlatform = (typeof reportPlatformValues)[number];

/**
 * Every value of `ReportKind`.
 */
export const reportKindValues = ["feedback", "crash", "diagnostics"] as const;
/**
 * What sort of report it is.
 *
 * - `feedback`: A note the person wrote.
 * - `crash`: A report about an error that stopped the app. It is never posted as a public issue.
 * - `diagnostics`: A report that carries diagnostics.
 */
export type ReportKind = (typeof reportKindValues)[number];

/**
 * Every value of `EntryPoint`.
 */
export const entryPointValues = ["settings", "menu", "crash", "item", "other"] as const;
/**
 * Where in the app the feedback sheet was opened from. An unrecognised value is read as other.
 *
 * - `settings`: Opened from the app's settings.
 * - `menu`: Opened from a menu or button.
 * - `crash`: Opened after a crash.
 * - `item`: Opened from an item, so the report is about that item.
 * - `other`: Opened from anywhere else, and what an unrecognised value is read as.
 */
export type EntryPoint = (typeof entryPointValues)[number];

/**
 * Every value of `AttachmentKind`.
 */
export const attachmentKindValues = ["screenshot", "diagnostics"] as const;
/**
 * What an attachment holds.
 *
 * - `screenshot`: A screenshot image.
 * - `diagnostics`: A diagnostics object.
 */
export type AttachmentKind = (typeof attachmentKindValues)[number];

/**
 * Every value of `ReceiptStatus`.
 */
export const receiptStatusValues = ["queued", "held", "live", "shipped", "closed", "unknown"] as const;
/**
 * How a stored report is getting on, as the server tells it. An unrecognised value is read as unknown.
 *
 * - `queued`: The server has the report and has not published it yet. A client shows it as still being checked.
 * - `held`: The server has the report and is holding it back for now. A client shows it as still being checked.
 * - `live`: The report is public as an issue, and the reply has its address.
 * - `shipped`: The change it led to has been released, and the reply names the version.
 * - `closed`: The report was looked at and closed without a change. A client shows it as closed and stops asking about it.
 * - `unknown`: The server does not say, and what an unrecognised value is read as. A client keeps whatever it last showed for the report.
 */
export type ReceiptStatus = (typeof receiptStatusValues)[number];

/**
 * The shared core of everything a client sends. Within v1 the schema only grows. A receiver keeps unknown fields and never refuses a report for having them.
 */
export interface Report {
  /**
   * Chosen once per report on the device. A repeat of the same key is answered with the id already given and stores nothing.
   */
  idempotencyKey: string;
  /**
   * The app id. Which repository it maps to is server configuration, never part of the contract.
   */
  app: string;
  /**
   * The version of the app that sent the report.
   */
  appVersion: string;
  /**
   * The kind of platform the app was running on.
   */
  platform: ReportPlatform;
  /**
   * What sort of report this is. A server never posts a report of kind crash as a public issue.
   */
  kind: ReportKind;
  /**
   * UTC, whole seconds.
   */
  reportedAt: string;
  /**
   * What the person agreed to share with this report.
   */
  consent: ReportConsent;
  /**
   * The contract version the sender speaks.
   */
  schemaVersion?: number;
  /**
   * The app's build number, when it has one.
   */
  build?: string;
  /**
   * A short description of the operating system or browser version.
   */
  osVersion?: string;
  /**
   * A random id made on the device. Never derived from the person.
   */
  installId?: string;
  /**
   * The client kit that sent the report, as its name and version, such as audimus-dart/0.2.0. It tells a server which kit a report came from and is never shown publicly.
   */
  clientVersion?: string;
  /**
   * True when the person did not write this report, so it is an error report sent after they agreed. A server never posts an automatic report as a public issue.
   */
  automatic?: boolean;
  /**
   * Where in the app the person opened the feedback sheet from.
   */
  entryPoint?: EntryPoint;
  /**
   * The person's own words. They are posted publicly, unless the report is automatic, is of kind crash or asks to be kept private.
   */
  note?: string;
  /**
   * An optional address for a reply. Never goes into a public issue.
   */
  email?: string;
  /**
   * The thing in the app the note is about, when the sheet was opened from one. Only its title, or its id when it has no title, appears in the public issue.
   */
  item?: ReportItem;
  /**
   * The error type of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused.
   */
  exception?: string;
  /**
   * The stack trace of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused.
   */
  stackTrace?: string;
  /**
   * A request to keep this report off GitHub. A server never posts a report as a public issue when this is true. When it does not trust the device it holds the report instead of ignoring the request, so a request is never turned into a public post. A client sets it true for every automatic report.
   */
  keepPrivate?: boolean;
  /**
   * What the app believed about the device when the note was written. Informational: the server decides for itself.
   */
  trustedDevice?: boolean;
  /**
   * Inline screenshots, for senders that make one request. Clients in this kit send each as its own attachment.
   */
  screenshots?: ScreenshotPart[];
  /**
   * Opaque and per app. Only present when the person ticked the box.
   */
  diagnostics?: Record<string, unknown>;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * The thing in the app that a note is about, such as a lesson, a recipe or a track.
 */
export interface ReportItem {
  /**
   * What sort of item it is, in the app's own words.
   */
  kind?: string;
  /**
   * The app's own id for the item.
   */
  id?: string;
  /**
   * A readable name for the item. It is what the public issue shows when it is present.
   */
  title?: string;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * What the person agreed to share. Diagnostics and screenshots are sent only when their box is true.
 */
export interface ReportConsent {
  /**
   * True when the person ticked the box to include diagnostics.
   */
  diagnostics: boolean;
  /**
   * True when the person ticked the box to attach a screenshot.
   */
  screenshot: boolean;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * One screenshot, as the app made it.
 */
export interface ScreenshotPart {
  /**
   * A file name for the screenshot.
   */
  name: string;
  /**
   * The media type of the image, such as image/jpeg.
   */
  mimeType: string;
  /**
   * The image bytes, base64 encoded. The decoded image may be at most the screenshot byte limit in the protocol constants.
   */
  base64: string;
  /**
   * The width of the image in pixels.
   */
  width?: number;
  /**
   * The height of the image in pixels.
   */
  height?: number;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * A screenshot or diagnostics sent on its own, after the report it belongs to.
 */
export interface AttachmentUpload {
  /**
   * Chosen once per attachment on the device. A repeat of the same key is answered with the id already given and stores nothing.
   */
  idempotencyKey: string;
  /**
   * The idempotency key of the report this belongs to.
   */
  reportKey: string;
  /**
   * The app id, the same as in the report this belongs to.
   */
  app: string;
  /**
   * Whether this attachment holds a screenshot or diagnostics.
   */
  kind: AttachmentKind;
  /**
   * The contract version the sender speaks.
   */
  schemaVersion?: number;
  /**
   * The screenshot, when the kind is screenshot.
   */
  screenshot?: ScreenshotPart;
  /**
   * The diagnostics, when the kind is diagnostics. Opaque and per app.
   */
  diagnostics?: Record<string, unknown>;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * The server's answer when it has stored a report or an attachment. A reply counts as accepted only when it is a 2xx whose JSON body has a non-empty string id.
 */
export interface AcceptedReply {
  /**
   * The server's id for what it stored.
   */
  id: string;
  /**
   * True when the server already had this idempotency key and has answered with the id it gave before.
   */
  duplicate?: boolean;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * The server's final no. A 4xx counts as a refusal only when its body is JSON with a string refused field and its status is not one of the statuses the protocol says are never final.
 */
export interface RefusalReply {
  /**
   * A short reason the server cannot accept it.
   */
  refused: string;
  /**
   * More detail for a person or a log. Optional.
   */
  detail?: string;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * The server's answer when a client asks how a stored report is getting on.
 */
export interface StatusReply {
  /**
   * How the report is getting on.
   */
  status: ReceiptStatus;
  /**
   * The address of the public issue, once there is one.
   */
  issueUrl?: string;
  /**
   * The number of the public issue on GitHub.
   */
  issueNumber?: number;
  /**
   * A version number, with or without a leading v.
   */
  shippedIn?: string;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * One report a client asks about in a batch.
 */
export interface StatusBatchQuery {
  /**
   * The id the server gave when it accepted the report.
   */
  id: string;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * A client's question about several reports at once.
 */
export interface StatusBatchRequest {
  /**
   * The reports to ask about, at most the number this field allows.
   */
  reports: StatusBatchQuery[];
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * How one report is getting on, inside a batch reply.
 */
export interface StatusBatchEntry {
  /**
   * The id of the report this entry is about.
   */
  id: string;
  /**
   * How the report is getting on.
   */
  status: ReceiptStatus;
  /**
   * The address of the public issue, once there is one.
   */
  issueUrl?: string;
  /**
   * The number of the public issue on GitHub.
   */
  issueNumber?: number;
  /**
   * A version number, with or without a leading v.
   */
  shippedIn?: string;
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * The server's answer to a batch question. A report the server does not know yet is left out, and the client asks again later.
 */
export interface StatusBatchReply {
  /**
   * One entry for each report the server knows.
   */
  statuses: StatusBatchEntry[];
  /**
   * Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
   */
  [extra: string]: unknown;
}

/**
 * The limits and patterns the report schema sets.
 */
export const schemaLimits = {
  /**
   * The pattern `idempotencyKey` must match in a `Report`.
   */
  reportIdempotencyKeyPattern: "^[A-Za-z0-9._-]{1,128}$",
  /**
   * The pattern `app` must match in a `Report`.
   */
  reportAppPattern: "^[a-z0-9][a-z0-9-]{0,62}$",
  /**
   * The most characters `appVersion` may have in a `Report`.
   */
  reportAppVersionMaxLength: 64,
  /**
   * The fewest characters `appVersion` may have in a `Report`.
   */
  reportAppVersionMinLength: 1,
  /**
   * The most characters `build` may have in a `Report`.
   */
  reportBuildMaxLength: 64,
  /**
   * The most characters `osVersion` may have in a `Report`.
   */
  reportOsVersionMaxLength: 64,
  /**
   * The most characters `installId` may have in a `Report`.
   */
  reportInstallIdMaxLength: 64,
  /**
   * The most characters `clientVersion` may have in a `Report`.
   */
  reportClientVersionMaxLength: 64,
  /**
   * The pattern `reportedAt` must match in a `Report`.
   */
  reportReportedAtPattern: "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z$",
  /**
   * The most characters `note` may have in a `Report`.
   */
  reportNoteMaxLength: 4000,
  /**
   * The most characters `email` may have in a `Report`.
   */
  reportEmailMaxLength: 254,
  /**
   * The most characters `exception` may have in a `Report`.
   */
  reportExceptionMaxLength: 200,
  /**
   * The most characters `stackTrace` may have in a `Report`.
   */
  reportStackTraceMaxLength: 100000,
  /**
   * The most items `screenshots` may hold in a `Report`.
   */
  reportScreenshotsMaxItems: 3,
  /**
   * The most characters `kind` may have in a `ReportItem`.
   */
  reportItemKindMaxLength: 64,
  /**
   * The most characters `id` may have in a `ReportItem`.
   */
  reportItemIdMaxLength: 200,
  /**
   * The most characters `title` may have in a `ReportItem`.
   */
  reportItemTitleMaxLength: 200,
  /**
   * The most characters `name` may have in a `ScreenshotPart`.
   */
  screenshotPartNameMaxLength: 200,
  /**
   * The most characters `mimeType` may have in a `ScreenshotPart`.
   */
  screenshotPartMimeTypeMaxLength: 100,
  /**
   * The pattern `idempotencyKey` must match in a `AttachmentUpload`.
   */
  attachmentUploadIdempotencyKeyPattern: "^[A-Za-z0-9._-]{1,128}$",
  /**
   * The pattern `reportKey` must match in a `AttachmentUpload`.
   */
  attachmentUploadReportKeyPattern: "^[A-Za-z0-9._-]{1,128}$",
  /**
   * The pattern `app` must match in a `AttachmentUpload`.
   */
  attachmentUploadAppPattern: "^[a-z0-9][a-z0-9-]{0,62}$",
  /**
   * The fewest characters `id` may have in a `AcceptedReply`.
   */
  acceptedReplyIdMinLength: 1,
  /**
   * The fewest characters `id` may have in a `StatusBatchQuery`.
   */
  statusBatchQueryIdMinLength: 1,
  /**
   * The most items `reports` may hold in a `StatusBatchRequest`.
   */
  statusBatchRequestReportsMaxItems: 50,
  /**
   * The fewest characters `id` may have in a `StatusBatchEntry`.
   */
  statusBatchEntryIdMinLength: 1,
} as const;

/**
 * The fields of a report that can reach the public issue, taken from the x-public marking in the report schema.
 */
export const reportPublicFields = ["app", "appVersion", "platform", "note", "item"] as const;
