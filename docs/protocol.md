# The Audimus protocol

This page is generated from `contract/protocol/protocol.v1.json`, `contract/protocol/protocol.v1.docs.json`,
`contract/schema/report.v1.schema.json` and `contract/issue/issue.v1.json` by `tools/gen/generate.py`.
Do not edit it by hand: change the contract and run the generator.

A client sends reports and attachments to a server over HTTP and asks how a report is getting on. Every request that stores something carries an idempotency key, so a request that is repeated after a lost reply stores nothing twice. Only the server can refuse a report for good, and it does so in one documented way. Every other reply, or no reply at all, means the client keeps what it has and tries again later.

## Endpoints

Paths are relative to the endpoint an app is configured with.

### Send a report

`POST /v1/reports`

Stores one report. The body is a report in canonical JSON, optionally gzip compressed. The idempotency key header carries the report's own key. A server posts a report as a public issue only when it is not automatic, is not of kind crash and is not marked keepPrivate. Any other report it keeps and never posts.

Request body: [Report](#report).

Request headers:

- `Idempotency-Key`: The request header that carries the idempotency key. The server answers a repeat of a key with the id it already gave.
- `Content-Type`: The header that names the media type of a body.
- `Content-Encoding`: The header that says a request body is compressed. It is optional.

| Status | When | Body |
| --- | --- | --- |
| `2xx` | Stored, or already stored under this key | [AcceptedReply](#acceptedreply) |
| `4xx` | Refused for good | [RefusalReply](#refusalreply) |

### Send an attachment

`POST /v1/attachments`

Stores one screenshot or one set of diagnostics for a report. A client sends it only after the server has accepted the report. The idempotency key header carries the attachment's own key.

Request body: [AttachmentUpload](#attachmentupload).

Request headers:

- `Idempotency-Key`: The request header that carries the idempotency key. The server answers a repeat of a key with the id it already gave.
- `Content-Type`: The header that names the media type of a body.
- `Content-Encoding`: The header that says a request body is compressed. It is optional.

| Status | When | Body |
| --- | --- | --- |
| `2xx` | Stored, or already stored under this key | [AcceptedReply](#acceptedreply) |
| `4xx` | Refused for good | [RefusalReply](#refusalreply) |

### Ask how a report is getting on

`GET /v1/reports/{id}/status`

Tells a client whether a stored report has become a public issue, and whether the change it led to has shipped. A client asks when the person opens the list of their notes.

There is no request body.

| Status | When | Body |
| --- | --- | --- |
| `2xx` | The server knows the report | [StatusReply](#statusreply) |
| `404` | The server does not know the report yet | none |

### Ask how several reports are getting on

`POST /v1/status`

Tells a client how each of several stored reports is getting on, so a person with a long list of notes costs one request and not one for each. A client uses it when the server offers it, and asks about each report on its own when the server answers 404.

Request body: [StatusBatchRequest](#statusbatchrequest).

Request headers:

- `Content-Type`: The header that names the media type of a body.
- `Content-Encoding`: The header that says a request body is compressed. It is optional.

| Status | When | Body |
| --- | --- | --- |
| `2xx` | The server offers this path | [StatusBatchReply](#statusbatchreply) |
| `404` | The server does not offer this path | none |

## How a client reads a reply

| Reply | Outcome | What the client does |
| --- | --- | --- |
| A 2xx whose JSON body has a non-empty string id | Accepted | The saved copy is deleted. |
| A 2xx without such an id, such as a sign-in page or a proxy's OK | Not yet | The item is kept and tried again. |
| A redirect, or a 5xx | Not yet | The item is kept and tried again. |
| A 404, 408, 425 or 429, whatever the body | Not yet | The item is kept and tried again. |
| Any other 4xx whose body is JSON with a string refused field | Refused | The item is dropped, and so are the attachments that waited for a refused report. The person is told it was not accepted. |
| Any other 4xx without such a body, such as an HTML 413 from a proxy | Not yet | The item is kept and tried again. |
| No reply, a timeout, or no connection | Not yet | The item is kept and tried again. No connection is counted apart from real attempts and sets no backoff. |

## Objects

### Report

The shared core of everything a client sends. Within v1 the schema only grows. A receiver keeps unknown fields and never refuses a report for having them.

| Field | Type | Required | In the public issue | Limits | Meaning |
| --- | --- | --- | --- | --- | --- |
| `idempotencyKey` | string | yes | no | matches `^[A-Za-z0-9._-]{1,128}$` | Chosen once per report on the device. A repeat of the same key is answered with the id already given and stores nothing. |
| `app` | string | yes | yes | matches `^[a-z0-9][a-z0-9-]{0,62}$` | The app id. Which repository it maps to is server configuration, never part of the contract. |
| `appVersion` | string | yes | yes | at most 64 characters; at least 1 character | The version of the app that sent the report. |
| `platform` | [ReportPlatform](#reportplatform) | yes | yes | - | The kind of platform the app was running on. |
| `kind` | [ReportKind](#reportkind) | yes | no | - | What sort of report this is. A server never posts a report of kind crash as a public issue. |
| `reportedAt` | string | yes | no | matches `^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$` | UTC, whole seconds. |
| `consent` | [ReportConsent](#reportconsent) | yes | no | - | What the person agreed to share with this report. |
| `schemaVersion` | integer | no | no | default `1` | The contract version the sender speaks. |
| `build` | string | no | no | at most 64 characters | The app's build number, when it has one. |
| `osVersion` | string | no | no | at most 64 characters | A short description of the operating system or browser version. |
| `installId` | string | no | no | at most 64 characters | A random id made on the device. Never derived from the person. |
| `clientVersion` | string | no | no | at most 64 characters | The client kit that sent the report, as its name and version, such as audimus-dart/0.2.0. It tells a server which kit a report came from and is never shown publicly. |
| `automatic` | boolean | no | no | default `false` | True when the person did not write this report, so it is an error report sent after they agreed. A server never posts an automatic report as a public issue. |
| `entryPoint` | [EntryPoint](#entrypoint) | no | no | - | Where in the app the person opened the feedback sheet from. |
| `note` | string | no | yes | at most 4000 characters | The person's own words. They are posted publicly, unless the report is automatic, is of kind crash or asks to be kept private. |
| `email` | string | no | no | at most 254 characters | An optional address for a reply. Never goes into a public issue. |
| `item` | [ReportItem](#reportitem) | no | yes | - | The thing in the app the note is about, when the sheet was opened from one. Only its title, or its id when it has no title, appears in the public issue. |
| `exception` | string | no | no | at most 200 characters | The error type of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused. |
| `stackTrace` | string | no | no | at most 100000 characters | The stack trace of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused. |
| `keepPrivate` | boolean | no | no | default `false` | A request to keep this report off GitHub. A server never posts a report as a public issue when this is true. When it does not trust the device it holds the report instead of ignoring the request, so a request is never turned into a public post. A client sets it true for every automatic report. |
| `trustedDevice` | boolean | no | no | default `false` | What the app believed about the device when the note was written. Informational: the server decides for itself. |
| `screenshots` | list of [ScreenshotPart](#screenshotpart) | no | no | at most 3 items | Inline screenshots, for senders that make one request. Clients in this kit send each as its own attachment. |
| `diagnostics` | object | no | no | - | Opaque and per app. Only present when the person ticked the box. |

### ReportItem

The thing in the app that a note is about, such as a lesson, a recipe or a track.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `kind` | string | no | at most 64 characters | What sort of item it is, in the app's own words. |
| `id` | string | no | at most 200 characters | The app's own id for the item. |
| `title` | string | no | at most 200 characters | A readable name for the item. It is what the public issue shows when it is present. |

### ReportConsent

What the person agreed to share. Diagnostics and screenshots are sent only when their box is true.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `diagnostics` | boolean | yes | - | True when the person ticked the box to include diagnostics. |
| `screenshot` | boolean | yes | - | True when the person ticked the box to attach a screenshot. |

### ScreenshotPart

One screenshot, as the app made it.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `name` | string | yes | at most 200 characters | A file name for the screenshot. |
| `mimeType` | string | yes | at most 100 characters | The media type of the image, such as image/jpeg. |
| `base64` | string | yes | - | The image bytes, base64 encoded. The decoded image may be at most the screenshot byte limit in the protocol constants. |
| `width` | integer | no | - | The width of the image in pixels. |
| `height` | integer | no | - | The height of the image in pixels. |

### AttachmentUpload

A screenshot or diagnostics sent on its own, after the report it belongs to.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `idempotencyKey` | string | yes | matches `^[A-Za-z0-9._-]{1,128}$` | Chosen once per attachment on the device. A repeat of the same key is answered with the id already given and stores nothing. |
| `reportKey` | string | yes | matches `^[A-Za-z0-9._-]{1,128}$` | The idempotency key of the report this belongs to. |
| `app` | string | yes | matches `^[a-z0-9][a-z0-9-]{0,62}$` | The app id, the same as in the report this belongs to. |
| `kind` | [AttachmentKind](#attachmentkind) | yes | - | Whether this attachment holds a screenshot or diagnostics. |
| `schemaVersion` | integer | no | default `1` | The contract version the sender speaks. |
| `screenshot` | [ScreenshotPart](#screenshotpart) | no | - | The screenshot, when the kind is screenshot. |
| `diagnostics` | object | no | - | The diagnostics, when the kind is diagnostics. Opaque and per app. |

### AcceptedReply

The server's answer when it has stored a report or an attachment. A reply counts as accepted only when it is a 2xx whose JSON body has a non-empty string id.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `id` | string | yes | at least 1 character | The server's id for what it stored. |
| `duplicate` | boolean | no | default `false` | True when the server already had this idempotency key and has answered with the id it gave before. |

### RefusalReply

The server's final no. A 4xx counts as a refusal only when its body is JSON with a string refused field and its status is not one of the statuses the protocol says are never final.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `refused` | string | yes | - | A short reason the server cannot accept it. |
| `detail` | string | no | - | More detail for a person or a log. Optional. |

### StatusReply

The server's answer when a client asks how a stored report is getting on.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `status` | [ReceiptStatus](#receiptstatus) | yes | - | How the report is getting on. |
| `issueUrl` | string | no | - | The address of the public issue, once there is one. |
| `issueNumber` | integer | no | - | The number of the public issue on GitHub. |
| `shippedIn` | string | no | - | A version number, with or without a leading v. |

### StatusBatchQuery

One report a client asks about in a batch.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `id` | string | yes | at least 1 character | The id the server gave when it accepted the report. |

### StatusBatchRequest

A client's question about several reports at once.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `reports` | list of [StatusBatchQuery](#statusbatchquery) | yes | at most 50 items | The reports to ask about, at most the number this field allows. |

### StatusBatchEntry

How one report is getting on, inside a batch reply.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `id` | string | yes | at least 1 character | The id of the report this entry is about. |
| `status` | [ReceiptStatus](#receiptstatus) | yes | - | How the report is getting on. |
| `issueUrl` | string | no | - | The address of the public issue, once there is one. |
| `issueNumber` | integer | no | - | The number of the public issue on GitHub. |
| `shippedIn` | string | no | - | A version number, with or without a leading v. |

### StatusBatchReply

The server's answer to a batch question. A report the server does not know yet is left out, and the client asks again later.

| Field | Type | Required | Limits | Meaning |
| --- | --- | --- | --- | --- |
| `statuses` | list of [StatusBatchEntry](#statusbatchentry) | yes | - | One entry for each report the server knows. |

## Enumerations

### ReportPlatform

The kind of platform an app runs on. An unrecognised value is read as other.

| Value | Meaning |
| --- | --- |
| `android` | An Android app. |
| `ios` | An iOS app. |
| `web` | A web app in a browser. |
| `desktop` | A desktop app. |
| `other` | Any other platform, and what an unrecognised value is read as. |

### ReportKind

What sort of report it is.

| Value | Meaning |
| --- | --- |
| `feedback` | A note the person wrote. |
| `crash` | A report about an error that stopped the app. It is never posted as a public issue. |
| `diagnostics` | A report that carries diagnostics. |

### EntryPoint

Where in the app the feedback sheet was opened from. An unrecognised value is read as other.

| Value | Meaning |
| --- | --- |
| `settings` | Opened from the app's settings. |
| `menu` | Opened from a menu or button. |
| `crash` | Opened after a crash. |
| `item` | Opened from an item, so the report is about that item. |
| `other` | Opened from anywhere else, and what an unrecognised value is read as. |

### AttachmentKind

What an attachment holds.

| Value | Meaning |
| --- | --- |
| `screenshot` | A screenshot image. |
| `diagnostics` | A diagnostics object. |

### ReceiptStatus

How a stored report is getting on, as the server tells it. An unrecognised value is read as unknown.

| Value | Meaning |
| --- | --- |
| `queued` | The server has the report and has not published it yet. A client shows it as still being checked. |
| `held` | The server has the report and is holding it back for now. A client shows it as still being checked. |
| `live` | The report is public as an issue, and the reply has its address. |
| `shipped` | The change it led to has been released, and the reply names the version. |
| `closed` | The report was looked at and closed without a change. A client shows it as closed and stops asking about it. |
| `unknown` | The server does not say, and what an unrecognised value is read as. A client keeps whatever it last showed for the report. |

## Constants

### General

| Name | Value | Meaning |
| --- | --- | --- |
| `version` | `1` | The protocol version this file describes. |

### headers

The names of the HTTP headers the protocol uses.

| Name | Value | Meaning |
| --- | --- | --- |
| `headers.idempotencyKey` | `Idempotency-Key` | The request header that carries the idempotency key. The server answers a repeat of a key with the id it already gave. |
| `headers.contentType` | `Content-Type` | The header that names the media type of a body. |
| `headers.contentEncoding` | `Content-Encoding` | The header that says a request body is compressed. It is optional. |
| `headers.retryAfter` | `Retry-After` | The reply header that asks a client to wait before trying again. A client reads it only on a 5xx or on a 404, 408, 425 or 429, and only as a whole number of seconds. It ignores an HTTP date, caps the wait at the longest backoff, and uses it only when it is longer than the backoff the client would use on its own. |

### mediaTypes

The media types of request and reply bodies.

| Name | Value | Meaning |
| --- | --- | --- |
| `mediaTypes.json` | `application/json` | The media type of every request and reply body. |

### encodings

The body encodings a client may use.

| Name | Value | Meaning |
| --- | --- | --- |
| `encodings.gzip` | `gzip` | The name of the optional compression. A client applies it when it has been given an encoder. |

### paths

The paths a server serves, relative to its endpoint.

| Name | Value | Meaning |
| --- | --- | --- |
| `paths.reports` | `/v1/reports` | Where a client sends a report. |
| `paths.attachments` | `/v1/attachments` | Where a client sends an attachment. |
| `paths.reportStatus` | `/v1/reports/{id}/status` | Where a client asks how a stored report is getting on. The id is the one the server gave when it accepted the report. |
| `paths.statusBatch` | `/v1/status` | Where a client asks how several stored reports are getting on in one request. A server that does not offer it answers 404, and the client asks about each report on its own instead. |

### limits

The sizes a client keeps attachments and requests within, and a server accepts.

| Name | Value | Meaning |
| --- | --- | --- |
| `limits.screenshotMaxBytes` | `2097152` | The largest screenshot a client sends, counted as image bytes before base64. A client refuses a bigger one when the note is saved, and a server may refuse it too. |
| `limits.diagnosticsMaxBytes` | `65536` | The largest diagnostics object a client sends, counted as the bytes of its canonical JSON. A client refuses a bigger one when the note is saved. |
| `limits.requestMaxBytes` | `4194304` | The largest request body a server accepts, as it arrives and before any decompression. A server refuses a bigger one with a 413 and a JSON refusal. |
| `limits.decompressedMaxBytes` | `16777216` | The largest a request body may be once decompressed. A server refuses a bigger one with a 413 and a JSON refusal. |

### endpoint

The rule for the address a client sends to.

| Name | Value | Meaning |
| --- | --- | --- |
| `endpoint.devPrefix` | `http://` | The prefix a client also accepts, in place of https, but only for a development host. |
| `endpoint.devHosts` | `localhost,127.0.0.1` | The hosts, separated by commas, that may be reached over plain http for development. |
| `endpoint.remainderPattern` | `^([A-Za-z0-9][A-Za-z0-9.-]*)(:([0-9]{1,5}))?(/[^\x00-\x20\x7f?#]*)?$` | What must follow the scheme of an endpoint: a host, an optional port, then an optional path with no whitespace, control character, query or fragment. Group 1 is the host and group 3 the port. |
| `endpoint.portMin` | `1` | The lowest port an endpoint may name. |
| `endpoint.portMax` | `65535` | The highest port an endpoint may name. |

### canonicalJson

How numbers are written in canonical JSON, the form every request body takes.

| Name | Value | Meaning |
| --- | --- | --- |
| `canonicalJson.maxSafeInteger` | `9007199254740991` | The largest whole number, in either direction, that canonical JSON writes. A larger one is an error, because not every language keeps it exactly. |
| `canonicalJson.largeExponent` | `21` | A number at or above ten to the power of this is written with an exponent, such as 1e+21, and a smaller one in full digits. |
| `canonicalJson.smallExponent` | `-6` | A number below ten to the power of this is written with an exponent, such as 1e-7, and a larger one as a plain decimal. |

### idempotencyKey

How the keys that make repeats safe are made.

| Name | Value | Meaning |
| --- | --- | --- |
| `idempotencyKey.prefix` | `ak_` | What every key a client makes starts with. |
| `idempotencyKey.randomLength` | `26` | How many random characters follow the prefix. |
| `idempotencyKey.alphabet` | `0123456789abcdefghjkmnpqrstvwxyz` | The characters the random part is made from. It leaves out i, l, o and u so a key is easy to read aloud. |
| `idempotencyKey.screenshotSuffix` | `.s` | Put after a report's key, then the number of the screenshot, to make that screenshot's key. |
| `idempotencyKey.diagnosticsSuffix` | `.d` | Put after a report's key to make the key of its diagnostics. |

### accepted

The fields of an accepted reply.

| Name | Value | Meaning |
| --- | --- | --- |
| `accepted.idField` | `id` | The field of an accepted reply that holds the id. |
| `accepted.duplicateField` | `duplicate` | The field of an accepted reply that is true when the server had seen the key before. |

### refusal

How a server refuses a report for good.

| Name | Value | Meaning |
| --- | --- | --- |
| `refusal.field` | `refused` | The field of a refusal that holds the reason. A 4xx is final only when its JSON body has this field as a string. |
| `refusal.neverFinalStatuses` | `404, 408, 425, 429` | Statuses that are never a final refusal, even with a JSON body: not found, request timeout, too early and too many requests. |
| `refusal.storedReasonMaxLength` | `500` | How many characters of a refusal's reason a client keeps beside the note it refused, so a long or hostile reason cannot fill the store. |

### retry

How a client backs off and when it stops a pass.

| Name | Value | Meaning |
| --- | --- | --- |
| `retry.backoffBaseSeconds` | `30` | The wait after a first failure. It doubles with each further failure. |
| `retry.backoffMaxSeconds` | `21600` | The longest the wait grows to. |
| `retry.stopAfterConsecutiveFailures` | `2` | How many failures in a row end a send pass. |
| `retry.passBudgetSeconds` | `480` | How long one send pass may run before it stops. |

### timeout

How long a client waits for a reply.

| Name | Value | Meaning |
| --- | --- | --- |
| `timeout.baseSeconds` | `30` | The request timeout before any allowance for the size of the body. |
| `timeout.bytesPerSecond` | `4096` | The upload speed the timeout assumes. One second is added for every this many bytes of body. |
| `timeout.minSeconds` | `45` | The shortest request timeout. |
| `timeout.maxSeconds` | `360` | The longest request timeout. |

### storage

The keys and sizes a client uses in the store it is given.

| Name | Value | Meaning |
| --- | --- | --- |
| `storage.layoutKey` | `audimus.layout` | The store key that holds the version of the layout the other keys follow. |
| `storage.layoutVersion` | `2` | The layout this version of the protocol writes. A store without the marker, or with an older one, is migrated and then marked. |
| `storage.entryPrefix` | `audimus.entry.` | The start of the store key of the details of every item waiting to be sent. The details are small and are rewritten after each failed try. |
| `storage.bodyPrefix` | `audimus.body.` | The start of the store key of the request body of every item waiting to be sent. A body is written once and never rewritten. |
| `storage.receiptPrefix` | `audimus.receipt.` | The start of the store key of each of the person's receipts. Each receipt has a key of its own, so two writers never overwrite each other's. |
| `storage.outboxPrefix` | `audimus.outbox.` | The start of the store key of every item waiting to be sent in layout 1, which kept each whole item under one key. It is read once to migrate and then deleted. |
| `storage.receipts` | `audimus.receipts` | The store key that held every receipt as one list in layout 1. It is read once to migrate and then deleted. |
| `storage.diagnosticsChoice` | `audimus.prefs.diagnostics` | The store key that remembers whether the diagnostics box was ticked last time. |
| `storage.crashChoice` | `audimus.prefs.crashChoice` | The store key that holds the choice about sending crash reports automatically. |
| `storage.receiptsKeep` | `200` | How many receipts a client keeps, newest first. |

### github

The public GitHub link a client can pre-fill.

| Name | Value | Meaning |
| --- | --- | --- |
| `github.newIssueUrl` | `https://github.com/{repo}/issues/new` | The address of GitHub's new issue page. The repo is owner and name, joined by a slash. |
| `github.titleParam` | `title` | The query parameter that carries the issue title. |
| `github.bodyParam` | `body` | The query parameter that carries the issue body. |
| `github.maxUrlLength` | `7500` | The longest pre-filled link a client builds, in characters. The note is trimmed to fit. |

### supportLink

The rule for a link an app may open for a person.

| Name | Value | Meaning |
| --- | --- | --- |
| `supportLink.prefix` | `https://` | What a usable link must start with, in any letter case. |
| `supportLink.remainderPattern` | `^([A-Za-z0-9][A-Za-z0-9.-]*)(:[0-9]{1,5})?([/?#][^\x00-\x20\x7f]*)?$` | What must follow the prefix: a host, an optional port, then an optional path, query or fragment with no whitespace or control character. |

### log

The client's in-memory log buffer.

| Name | Value | Meaning |
| --- | --- | --- |
| `log.capacity` | `400` | How many lines the log buffer keeps. The oldest go first. |
| `log.maxLineLength` | `300` | The longest a log line may be, in code points, before it is cut. |
| `log.mergeWindow` | `8` | How many of the newest lines are searched for a repeat to merge into. |

### emoji

The tables that decide what counts as an emoji in wording.

| Name | Value | Meaning |
| --- | --- | --- |
| `emoji.astralStart` | `126976` | The first code point from which every code point is read as an emoji. |
| `emoji.variationSelector` | `65039` | The code point that asks for the emoji form of a symbol. |
| `emoji.zeroWidthJoiner` | `8205` | The code point that joins emoji into one. |
| `emoji.keycapMark` | `8419` | The code point that ends a keycap emoji. |
| `emoji.keycapBases` | `0123456789#*` | The characters that can start a keycap emoji. |
| `emoji.symbolRanges` | a list of 14 numbers | Pairs of first and last code points of symbols that are an emoji only when a variation selector follows. |
| `emoji.defaultRanges` | a list of 66 numbers | Pairs of first and last code points that are an emoji on their own. |

## The public issue

The public issue is built from the note, the app name, version and platform, and the item if there is one. It never carries the email, diagnostics or screenshots. The same text is used for the issue a server creates and for the link a person can use to post under their own GitHub account.

| Name | Value | Meaning |
| --- | --- | --- |
| `version` | `1` | The version of the issue template. |
| `ellipsis` | `…` | What replaces the end of a title or a note that had to be cut. |
| `titleMaxLength` | `80` | The longest an issue title may be, in code points, ellipsis included. |
| `titleFallback` | `Feedback from the app` | The title used when the note has no line to take one from. |
| `facts` | `{app} {appVersion} · {platform}` | The line that names the app, its version and the platform. |
| `factsItem` | ` · {item}` | Added to the facts line when the note is about an item. |
| `reference` | `🔖 {ref}` | The line that carries the report's reference once the server has given one. |
| `referencePattern` | `^fb_[0-9A-Z]{6,12}$` | What a reference the server gives must look like. |
| `bodyWithReference` | `{note}\n\n{facts}\n\n{reference}` | The issue body when there is a reference. |
| `bodyWithoutReference` | `{note}\n\n{facts}` | The issue body when there is no reference yet, as in a pre-filled link. |
