export const reportPlatformValues = ["android", "ios", "web", "desktop", "other"] as const;
export type ReportPlatform = (typeof reportPlatformValues)[number];

export const reportKindValues = ["feedback", "crash", "diagnostics"] as const;
export type ReportKind = (typeof reportKindValues)[number];

export const entryPointValues = ["settings", "menu", "crash", "item", "other"] as const;
export type EntryPoint = (typeof entryPointValues)[number];

export const attachmentKindValues = ["screenshot", "diagnostics"] as const;
export type AttachmentKind = (typeof attachmentKindValues)[number];

export const receiptStatusValues = ["queued", "held", "live", "shipped", "unknown"] as const;
export type ReceiptStatus = (typeof receiptStatusValues)[number];

export interface Report {
  idempotencyKey: string;
  app: string;
  appVersion: string;
  platform: ReportPlatform;
  kind: ReportKind;
  reportedAt: string;
  consent: ReportConsent;
  schemaVersion?: number;
  build?: string;
  osVersion?: string;
  installId?: string;
  automatic?: boolean;
  entryPoint?: EntryPoint;
  note?: string;
  email?: string;
  item?: ReportItem;
  exception?: string;
  stackTrace?: string;
  keepPrivate?: boolean;
  trustedDevice?: boolean;
  screenshots?: ScreenshotPart[];
  diagnostics?: Record<string, unknown>;
  [extra: string]: unknown;
}

export interface ReportItem {
  kind?: string;
  id?: string;
  title?: string;
  [extra: string]: unknown;
}

export interface ReportConsent {
  diagnostics: boolean;
  screenshot: boolean;
  [extra: string]: unknown;
}

export interface ScreenshotPart {
  name: string;
  mimeType: string;
  base64: string;
  width?: number;
  height?: number;
  [extra: string]: unknown;
}

export interface AttachmentUpload {
  idempotencyKey: string;
  reportKey: string;
  app: string;
  kind: AttachmentKind;
  schemaVersion?: number;
  screenshot?: ScreenshotPart;
  diagnostics?: Record<string, unknown>;
  [extra: string]: unknown;
}

export interface AcceptedReply {
  id: string;
  duplicate?: boolean;
  [extra: string]: unknown;
}

export interface RefusalReply {
  refused: string;
  detail?: string;
  [extra: string]: unknown;
}

export interface StatusReply {
  status: ReceiptStatus;
  issueUrl?: string;
  issueNumber?: number;
  shippedIn?: string;
  [extra: string]: unknown;
}

export const schemaLimits = {
  reportIdempotencyKeyPattern: "^[A-Za-z0-9._-]{1,128}$",
  reportAppPattern: "^[a-z0-9][a-z0-9-]{0,62}$",
  reportAppVersionMaxLength: 64,
  reportAppVersionMinLength: 1,
  reportBuildMaxLength: 64,
  reportOsVersionMaxLength: 64,
  reportInstallIdMaxLength: 64,
  reportReportedAtPattern: "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z$",
  reportNoteMaxLength: 4000,
  reportEmailMaxLength: 254,
  reportExceptionMaxLength: 200,
  reportStackTraceMaxLength: 100000,
  reportScreenshotsMaxItems: 3,
  reportItemKindMaxLength: 64,
  reportItemIdMaxLength: 200,
  reportItemTitleMaxLength: 200,
  screenshotPartNameMaxLength: 200,
  screenshotPartMimeTypeMaxLength: 100,
  attachmentUploadIdempotencyKeyPattern: "^[A-Za-z0-9._-]{1,128}$",
  attachmentUploadReportKeyPattern: "^[A-Za-z0-9._-]{1,128}$",
  attachmentUploadAppPattern: "^[a-z0-9][a-z0-9-]{0,62}$",
  acceptedReplyIdMinLength: 1,
} as const;
