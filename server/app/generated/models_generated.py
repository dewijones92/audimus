from __future__ import annotations

from dataclasses import dataclass, field
from enum import Enum
from typing import Any, Optional

def _require(data, key):
    if key not in data or data[key] is None:
        raise ValueError(f"missing required field {key!r}")
    return data[key]


def _check(value, expected, key):
    if expected is int and isinstance(value, bool):
        raise ValueError(f"field {key!r} must be a whole number")
    if not isinstance(value, expected):
        raise ValueError(f"field {key!r} must be {expected.__name__}")
    return value


def _unknown(data, known):
    return {key: value for key, value in data.items() if key not in known}


class ReportPlatform(str, Enum):
    """The kind of platform an app runs on. An unrecognised value is read as other."""

    #: An Android app.
    ANDROID = "android"
    #: An iOS app.
    IOS = "ios"
    #: A web app in a browser.
    WEB = "web"
    #: A desktop app.
    DESKTOP = "desktop"
    #: Any other platform, and what an unrecognised value is read as.
    OTHER = "other"

    @classmethod
    def from_wire(cls, value: str) -> "ReportPlatform":
        for member in cls:
            if member.value == value:
                return member
        return cls.OTHER


class ReportKind(str, Enum):
    """What sort of report it is."""

    #: A note the person wrote.
    FEEDBACK = "feedback"
    #: A report about an error that stopped the app. It is never posted as a public issue.
    CRASH = "crash"
    #: A report that carries diagnostics.
    DIAGNOSTICS = "diagnostics"

    @classmethod
    def from_wire(cls, value: str) -> "ReportKind":
        for member in cls:
            if member.value == value:
                return member
        raise ValueError(f"unknown ReportKind value {value!r}")


class EntryPoint(str, Enum):
    """Where in the app the feedback sheet was opened from. An unrecognised value is read as other."""

    #: Opened from the app's settings.
    SETTINGS = "settings"
    #: Opened from a menu or button.
    MENU = "menu"
    #: Opened after a crash.
    CRASH = "crash"
    #: Opened from an item, so the report is about that item.
    ITEM = "item"
    #: Opened from anywhere else, and what an unrecognised value is read as.
    OTHER = "other"

    @classmethod
    def from_wire(cls, value: str) -> "EntryPoint":
        for member in cls:
            if member.value == value:
                return member
        return cls.OTHER


class AttachmentKind(str, Enum):
    """What an attachment holds."""

    #: A screenshot image.
    SCREENSHOT = "screenshot"
    #: A diagnostics object.
    DIAGNOSTICS = "diagnostics"

    @classmethod
    def from_wire(cls, value: str) -> "AttachmentKind":
        for member in cls:
            if member.value == value:
                return member
        raise ValueError(f"unknown AttachmentKind value {value!r}")


class ReceiptStatus(str, Enum):
    """How a stored report is getting on, as the server tells it. An unrecognised value is read as unknown."""

    #: The server has the report and has not published it yet. A client shows it as still being checked.
    QUEUED = "queued"
    #: The server has the report and is holding it back for now. A client shows it as still being checked.
    HELD = "held"
    #: The report is public as an issue, and the reply has its address.
    LIVE = "live"
    #: The change it led to has been released, and the reply names the version.
    SHIPPED = "shipped"
    #: The report was looked at and closed without a change. A client shows it as closed and stops asking about it.
    CLOSED = "closed"
    #: The server does not say, and what an unrecognised value is read as. A client keeps whatever it last showed for the report.
    UNKNOWN = "unknown"

    @classmethod
    def from_wire(cls, value: str) -> "ReceiptStatus":
        for member in cls:
            if member.value == value:
                return member
        return cls.UNKNOWN


@dataclass(frozen=True)
class Report:
    """The shared core of everything a client sends. Within v1 the schema only grows. A receiver keeps unknown fields and never refuses a report for having them.

    Attributes:
        idempotency_key: Chosen once per report on the device. A repeat of the same key is answered with the id already given and stores nothing.
        app: The app id. Which repository it maps to is server configuration, never part of the contract.
        app_version: The version of the app that sent the report.
        platform: The kind of platform the app was running on.
        kind: What sort of report this is. A server never posts a report of kind crash as a public issue.
        reported_at: UTC, whole seconds.
        consent: What the person agreed to share with this report.
        schema_version: The contract version the sender speaks.
        build: The app's build number, when it has one.
        os_version: A short description of the operating system or browser version.
        install_id: A random id made on the device. Never derived from the person.
        client_version: The client kit that sent the report, as its name and version, such as audimus-dart/0.2.0. It tells a server which kit a report came from and is never shown publicly.
        automatic: True when the person did not write this report, so it is an error report sent after they agreed. A server never posts an automatic report as a public issue.
        entry_point: Where in the app the person opened the feedback sheet from.
        note: The person's own words. They are posted publicly, unless the report is automatic, is of kind crash or asks to be kept private.
        email: An optional address for a reply. Never goes into a public issue.
        item: The thing in the app the note is about, when the sheet was opened from one. Only its title, or its id when it has no title, appears in the public issue.
        exception: The error type of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused.
        stack_trace: The stack trace of a crash. Clients cut it to this limit before saving, so a long value never gets a report refused.
        keep_private: A request to keep this report off GitHub. A server never posts a report as a public issue when this is true. When it does not trust the device it holds the report instead of ignoring the request, so a request is never turned into a public post. A client sets it true for every automatic report.
        trusted_device: What the app believed about the device when the note was written. Informational: the server decides for itself.
        screenshots: Inline screenshots, for senders that make one request. Clients in this kit send each as its own attachment.
        diagnostics: Opaque and per app. Only present when the person ticked the box.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    idempotency_key: str
    app: str
    app_version: str
    platform: ReportPlatform
    kind: ReportKind
    reported_at: str
    consent: ReportConsent
    schema_version: int = 1
    build: Optional[str] = None
    os_version: Optional[str] = None
    install_id: Optional[str] = None
    client_version: Optional[str] = None
    automatic: bool = False
    entry_point: Optional[EntryPoint] = None
    note: Optional[str] = None
    email: Optional[str] = None
    item: Optional[ReportItem] = None
    exception: Optional[str] = None
    stack_trace: Optional[str] = None
    keep_private: bool = False
    trusted_device: bool = False
    screenshots: Optional[list[ScreenshotPart]] = None
    diagnostics: Optional[dict[str, Any]] = None
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"idempotencyKey", "app", "appVersion", "platform", "kind", "reportedAt", "consent", "schemaVersion", "build", "osVersion", "installId", "clientVersion", "automatic", "entryPoint", "note", "email", "item", "exception", "stackTrace", "keepPrivate", "trustedDevice", "screenshots", "diagnostics"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "Report":
        return cls(
            idempotency_key=_check(_require(data, "idempotencyKey"), str, "idempotencyKey"),
            app=_check(_require(data, "app"), str, "app"),
            app_version=_check(_require(data, "appVersion"), str, "appVersion"),
            platform=ReportPlatform.from_wire(_check(_require(data, "platform"), str, "platform")),
            kind=ReportKind.from_wire(_check(_require(data, "kind"), str, "kind")),
            reported_at=_check(_require(data, "reportedAt"), str, "reportedAt"),
            consent=ReportConsent.from_dict(_check(_require(data, "consent"), dict, "consent")),
            schema_version=(_check(data["schemaVersion"], int, "schemaVersion") if data.get("schemaVersion") is not None else 1),
            build=(_check(data["build"], str, "build") if data.get("build") is not None else None),
            os_version=(_check(data["osVersion"], str, "osVersion") if data.get("osVersion") is not None else None),
            install_id=(_check(data["installId"], str, "installId") if data.get("installId") is not None else None),
            client_version=(_check(data["clientVersion"], str, "clientVersion") if data.get("clientVersion") is not None else None),
            automatic=(_check(data["automatic"], bool, "automatic") if data.get("automatic") is not None else False),
            entry_point=(EntryPoint.from_wire(_check(data["entryPoint"], str, "entryPoint")) if data.get("entryPoint") is not None else None),
            note=(_check(data["note"], str, "note") if data.get("note") is not None else None),
            email=(_check(data["email"], str, "email") if data.get("email") is not None else None),
            item=(ReportItem.from_dict(_check(data["item"], dict, "item")) if data.get("item") is not None else None),
            exception=(_check(data["exception"], str, "exception") if data.get("exception") is not None else None),
            stack_trace=(_check(data["stackTrace"], str, "stackTrace") if data.get("stackTrace") is not None else None),
            keep_private=(_check(data["keepPrivate"], bool, "keepPrivate") if data.get("keepPrivate") is not None else False),
            trusted_device=(_check(data["trustedDevice"], bool, "trustedDevice") if data.get("trustedDevice") is not None else False),
            screenshots=([ScreenshotPart.from_dict(_check(item, dict, "screenshots")) for item in _check(data["screenshots"], list, "screenshots")] if data.get("screenshots") is not None else None),
            diagnostics=(_check(data["diagnostics"], dict, "diagnostics") if data.get("diagnostics") is not None else None),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["idempotencyKey"] = self.idempotency_key
        result["app"] = self.app
        result["appVersion"] = self.app_version
        result["platform"] = self.platform.value
        result["kind"] = self.kind.value
        result["reportedAt"] = self.reported_at
        result["consent"] = self.consent.to_dict()
        result["schemaVersion"] = self.schema_version
        if self.build is not None:
            result["build"] = self.build
        if self.os_version is not None:
            result["osVersion"] = self.os_version
        if self.install_id is not None:
            result["installId"] = self.install_id
        if self.client_version is not None:
            result["clientVersion"] = self.client_version
        result["automatic"] = self.automatic
        if self.entry_point is not None:
            result["entryPoint"] = self.entry_point.value
        if self.note is not None:
            result["note"] = self.note
        if self.email is not None:
            result["email"] = self.email
        if self.item is not None:
            result["item"] = self.item.to_dict()
        if self.exception is not None:
            result["exception"] = self.exception
        if self.stack_trace is not None:
            result["stackTrace"] = self.stack_trace
        result["keepPrivate"] = self.keep_private
        result["trustedDevice"] = self.trusted_device
        if self.screenshots is not None:
            result["screenshots"] = [item.to_dict() for item in self.screenshots]
        if self.diagnostics is not None:
            result["diagnostics"] = self.diagnostics
        return result


@dataclass(frozen=True)
class ReportItem:
    """The thing in the app that a note is about, such as a lesson, a recipe or a track.

    Attributes:
        kind: What sort of item it is, in the app's own words.
        id: The app's own id for the item.
        title: A readable name for the item. It is what the public issue shows when it is present.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    kind: Optional[str] = None
    id: Optional[str] = None
    title: Optional[str] = None
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"kind", "id", "title"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "ReportItem":
        return cls(
            kind=(_check(data["kind"], str, "kind") if data.get("kind") is not None else None),
            id=(_check(data["id"], str, "id") if data.get("id") is not None else None),
            title=(_check(data["title"], str, "title") if data.get("title") is not None else None),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        if self.kind is not None:
            result["kind"] = self.kind
        if self.id is not None:
            result["id"] = self.id
        if self.title is not None:
            result["title"] = self.title
        return result


@dataclass(frozen=True)
class ReportConsent:
    """What the person agreed to share. Diagnostics and screenshots are sent only when their box is true.

    Attributes:
        diagnostics: True when the person ticked the box to include diagnostics.
        screenshot: True when the person ticked the box to attach a screenshot.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    diagnostics: bool
    screenshot: bool
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"diagnostics", "screenshot"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "ReportConsent":
        return cls(
            diagnostics=_check(_require(data, "diagnostics"), bool, "diagnostics"),
            screenshot=_check(_require(data, "screenshot"), bool, "screenshot"),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["diagnostics"] = self.diagnostics
        result["screenshot"] = self.screenshot
        return result


@dataclass(frozen=True)
class ScreenshotPart:
    """One screenshot, as the app made it.

    Attributes:
        name: A file name for the screenshot.
        mime_type: The media type of the image, such as image/jpeg.
        base64: The image bytes, base64 encoded. The decoded image may be at most the screenshot byte limit in the protocol constants.
        width: The width of the image in pixels.
        height: The height of the image in pixels.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    name: str
    mime_type: str
    base64: str
    width: Optional[int] = None
    height: Optional[int] = None
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"name", "mimeType", "base64", "width", "height"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "ScreenshotPart":
        return cls(
            name=_check(_require(data, "name"), str, "name"),
            mime_type=_check(_require(data, "mimeType"), str, "mimeType"),
            base64=_check(_require(data, "base64"), str, "base64"),
            width=(_check(data["width"], int, "width") if data.get("width") is not None else None),
            height=(_check(data["height"], int, "height") if data.get("height") is not None else None),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["name"] = self.name
        result["mimeType"] = self.mime_type
        result["base64"] = self.base64
        if self.width is not None:
            result["width"] = self.width
        if self.height is not None:
            result["height"] = self.height
        return result


@dataclass(frozen=True)
class AttachmentUpload:
    """A screenshot or diagnostics sent on its own, after the report it belongs to.

    Attributes:
        idempotency_key: Chosen once per attachment on the device. A repeat of the same key is answered with the id already given and stores nothing.
        report_key: The idempotency key of the report this belongs to.
        app: The app id, the same as in the report this belongs to.
        kind: Whether this attachment holds a screenshot or diagnostics.
        schema_version: The contract version the sender speaks.
        screenshot: The screenshot, when the kind is screenshot.
        diagnostics: The diagnostics, when the kind is diagnostics. Opaque and per app.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    idempotency_key: str
    report_key: str
    app: str
    kind: AttachmentKind
    schema_version: int = 1
    screenshot: Optional[ScreenshotPart] = None
    diagnostics: Optional[dict[str, Any]] = None
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"idempotencyKey", "reportKey", "app", "kind", "schemaVersion", "screenshot", "diagnostics"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "AttachmentUpload":
        return cls(
            idempotency_key=_check(_require(data, "idempotencyKey"), str, "idempotencyKey"),
            report_key=_check(_require(data, "reportKey"), str, "reportKey"),
            app=_check(_require(data, "app"), str, "app"),
            kind=AttachmentKind.from_wire(_check(_require(data, "kind"), str, "kind")),
            schema_version=(_check(data["schemaVersion"], int, "schemaVersion") if data.get("schemaVersion") is not None else 1),
            screenshot=(ScreenshotPart.from_dict(_check(data["screenshot"], dict, "screenshot")) if data.get("screenshot") is not None else None),
            diagnostics=(_check(data["diagnostics"], dict, "diagnostics") if data.get("diagnostics") is not None else None),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["idempotencyKey"] = self.idempotency_key
        result["reportKey"] = self.report_key
        result["app"] = self.app
        result["kind"] = self.kind.value
        result["schemaVersion"] = self.schema_version
        if self.screenshot is not None:
            result["screenshot"] = self.screenshot.to_dict()
        if self.diagnostics is not None:
            result["diagnostics"] = self.diagnostics
        return result


@dataclass(frozen=True)
class AcceptedReply:
    """The server's answer when it has stored a report or an attachment. A reply counts as accepted only when it is a 2xx whose JSON body has a non-empty string id.

    Attributes:
        id: The server's id for what it stored.
        duplicate: True when the server already had this idempotency key and has answered with the id it gave before.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    id: str
    duplicate: bool = False
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"id", "duplicate"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "AcceptedReply":
        return cls(
            id=_check(_require(data, "id"), str, "id"),
            duplicate=(_check(data["duplicate"], bool, "duplicate") if data.get("duplicate") is not None else False),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["id"] = self.id
        result["duplicate"] = self.duplicate
        return result


@dataclass(frozen=True)
class RefusalReply:
    """The server's final no. A 4xx counts as a refusal only when its body is JSON with a string refused field and its status is not one of the statuses the protocol says are never final.

    Attributes:
        refused: A short reason the server cannot accept it.
        detail: More detail for a person or a log. Optional.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    refused: str
    detail: Optional[str] = None
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"refused", "detail"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "RefusalReply":
        return cls(
            refused=_check(_require(data, "refused"), str, "refused"),
            detail=(_check(data["detail"], str, "detail") if data.get("detail") is not None else None),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["refused"] = self.refused
        if self.detail is not None:
            result["detail"] = self.detail
        return result


@dataclass(frozen=True)
class StatusReply:
    """The server's answer when a client asks how a stored report is getting on.

    Attributes:
        status: How the report is getting on.
        issue_url: The address of the public issue, once there is one.
        issue_number: The number of the public issue on GitHub.
        shipped_in: A version number, with or without a leading v.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    status: ReceiptStatus
    issue_url: Optional[str] = None
    issue_number: Optional[int] = None
    shipped_in: Optional[str] = None
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"status", "issueUrl", "issueNumber", "shippedIn"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "StatusReply":
        return cls(
            status=ReceiptStatus.from_wire(_check(_require(data, "status"), str, "status")),
            issue_url=(_check(data["issueUrl"], str, "issueUrl") if data.get("issueUrl") is not None else None),
            issue_number=(_check(data["issueNumber"], int, "issueNumber") if data.get("issueNumber") is not None else None),
            shipped_in=(_check(data["shippedIn"], str, "shippedIn") if data.get("shippedIn") is not None else None),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["status"] = self.status.value
        if self.issue_url is not None:
            result["issueUrl"] = self.issue_url
        if self.issue_number is not None:
            result["issueNumber"] = self.issue_number
        if self.shipped_in is not None:
            result["shippedIn"] = self.shipped_in
        return result


@dataclass(frozen=True)
class StatusBatchQuery:
    """One report a client asks about in a batch.

    Attributes:
        id: The id the server gave when it accepted the report.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    id: str
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"id"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "StatusBatchQuery":
        return cls(
            id=_check(_require(data, "id"), str, "id"),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["id"] = self.id
        return result


@dataclass(frozen=True)
class StatusBatchRequest:
    """A client's question about several reports at once.

    Attributes:
        reports: The reports to ask about, at most the number this field allows.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    reports: list[StatusBatchQuery]
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"reports"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "StatusBatchRequest":
        return cls(
            reports=[StatusBatchQuery.from_dict(_check(item, dict, "reports")) for item in _check(_require(data, "reports"), list, "reports")],
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["reports"] = [item.to_dict() for item in self.reports]
        return result


@dataclass(frozen=True)
class StatusBatchEntry:
    """How one report is getting on, inside a batch reply.

    Attributes:
        id: The id of the report this entry is about.
        status: How the report is getting on.
        issue_url: The address of the public issue, once there is one.
        issue_number: The number of the public issue on GitHub.
        shipped_in: A version number, with or without a leading v.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    id: str
    status: ReceiptStatus
    issue_url: Optional[str] = None
    issue_number: Optional[int] = None
    shipped_in: Optional[str] = None
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"id", "status", "issueUrl", "issueNumber", "shippedIn"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "StatusBatchEntry":
        return cls(
            id=_check(_require(data, "id"), str, "id"),
            status=ReceiptStatus.from_wire(_check(_require(data, "status"), str, "status")),
            issue_url=(_check(data["issueUrl"], str, "issueUrl") if data.get("issueUrl") is not None else None),
            issue_number=(_check(data["issueNumber"], int, "issueNumber") if data.get("issueNumber") is not None else None),
            shipped_in=(_check(data["shippedIn"], str, "shippedIn") if data.get("shippedIn") is not None else None),
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["id"] = self.id
        result["status"] = self.status.value
        if self.issue_url is not None:
            result["issueUrl"] = self.issue_url
        if self.issue_number is not None:
            result["issueNumber"] = self.issue_number
        if self.shipped_in is not None:
            result["shippedIn"] = self.shipped_in
        return result


@dataclass(frozen=True)
class StatusBatchReply:
    """The server's answer to a batch question. A report the server does not know yet is left out, and the client asks again later.

    Attributes:
        statuses: One entry for each report the server knows.
        extra: Fields the contract does not know yet. They are kept, so a newer sender's data is not lost.
    """

    statuses: list[StatusBatchEntry]
    extra: dict[str, Any] = field(default_factory=dict)

    KNOWN_FIELDS = frozenset({"statuses"})

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "StatusBatchReply":
        return cls(
            statuses=[StatusBatchEntry.from_dict(_check(item, dict, "statuses")) for item in _check(_require(data, "statuses"), list, "statuses")],
            extra=_unknown(data, cls.KNOWN_FIELDS),
        )

    def to_dict(self) -> dict[str, Any]:
        result: dict[str, Any] = dict(self.extra)
        result["statuses"] = [item.to_dict() for item in self.statuses]
        return result


#: The pattern `idempotencyKey` must match in a `Report`.
REPORT_IDEMPOTENCY_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}$"
#: The pattern `app` must match in a `Report`.
REPORT_APP_PATTERN = "^[a-z0-9][a-z0-9-]{0,62}$"
#: The most characters `appVersion` may have in a `Report`.
REPORT_APP_VERSION_MAX_LENGTH = 64
#: The fewest characters `appVersion` may have in a `Report`.
REPORT_APP_VERSION_MIN_LENGTH = 1
#: The most characters `build` may have in a `Report`.
REPORT_BUILD_MAX_LENGTH = 64
#: The most characters `osVersion` may have in a `Report`.
REPORT_OS_VERSION_MAX_LENGTH = 64
#: The most characters `installId` may have in a `Report`.
REPORT_INSTALL_ID_MAX_LENGTH = 64
#: The most characters `clientVersion` may have in a `Report`.
REPORT_CLIENT_VERSION_MAX_LENGTH = 64
#: The pattern `reportedAt` must match in a `Report`.
REPORT_REPORTED_AT_PATTERN = "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z$"
#: The most characters `note` may have in a `Report`.
REPORT_NOTE_MAX_LENGTH = 4000
#: The most characters `email` may have in a `Report`.
REPORT_EMAIL_MAX_LENGTH = 254
#: The most characters `exception` may have in a `Report`.
REPORT_EXCEPTION_MAX_LENGTH = 200
#: The most characters `stackTrace` may have in a `Report`.
REPORT_STACK_TRACE_MAX_LENGTH = 100000
#: The most items `screenshots` may hold in a `Report`.
REPORT_SCREENSHOTS_MAX_ITEMS = 3
#: The most characters `kind` may have in a `ReportItem`.
REPORT_ITEM_KIND_MAX_LENGTH = 64
#: The most characters `id` may have in a `ReportItem`.
REPORT_ITEM_ID_MAX_LENGTH = 200
#: The most characters `title` may have in a `ReportItem`.
REPORT_ITEM_TITLE_MAX_LENGTH = 200
#: The most characters `name` may have in a `ScreenshotPart`.
SCREENSHOT_PART_NAME_MAX_LENGTH = 200
#: The most characters `mimeType` may have in a `ScreenshotPart`.
SCREENSHOT_PART_MIME_TYPE_MAX_LENGTH = 100
#: The pattern `idempotencyKey` must match in a `AttachmentUpload`.
ATTACHMENT_UPLOAD_IDEMPOTENCY_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}$"
#: The pattern `reportKey` must match in a `AttachmentUpload`.
ATTACHMENT_UPLOAD_REPORT_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}$"
#: The pattern `app` must match in a `AttachmentUpload`.
ATTACHMENT_UPLOAD_APP_PATTERN = "^[a-z0-9][a-z0-9-]{0,62}$"
#: The fewest characters `id` may have in a `AcceptedReply`.
ACCEPTED_REPLY_ID_MIN_LENGTH = 1
#: The fewest characters `id` may have in a `StatusBatchQuery`.
STATUS_BATCH_QUERY_ID_MIN_LENGTH = 1
#: The most items `reports` may hold in a `StatusBatchRequest`.
STATUS_BATCH_REQUEST_REPORTS_MAX_ITEMS = 50
#: The fewest characters `id` may have in a `StatusBatchEntry`.
STATUS_BATCH_ENTRY_ID_MIN_LENGTH = 1


#: The fields of a report that can reach the public issue, taken from the x-public marking in the report schema.
REPORT_PUBLIC_FIELDS = ("app", "appVersion", "platform", "note", "item",)
