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
    ANDROID = "android"
    IOS = "ios"
    WEB = "web"
    DESKTOP = "desktop"
    OTHER = "other"

    @classmethod
    def from_wire(cls, value: str) -> "ReportPlatform":
        for member in cls:
            if member.value == value:
                return member
        return cls.OTHER


class ReportKind(str, Enum):
    FEEDBACK = "feedback"
    CRASH = "crash"
    DIAGNOSTICS = "diagnostics"

    @classmethod
    def from_wire(cls, value: str) -> "ReportKind":
        for member in cls:
            if member.value == value:
                return member
        raise ValueError(f"unknown ReportKind value {value!r}")


class EntryPoint(str, Enum):
    SETTINGS = "settings"
    MENU = "menu"
    CRASH = "crash"
    ITEM = "item"
    OTHER = "other"

    @classmethod
    def from_wire(cls, value: str) -> "EntryPoint":
        for member in cls:
            if member.value == value:
                return member
        return cls.OTHER


class AttachmentKind(str, Enum):
    SCREENSHOT = "screenshot"
    DIAGNOSTICS = "diagnostics"

    @classmethod
    def from_wire(cls, value: str) -> "AttachmentKind":
        for member in cls:
            if member.value == value:
                return member
        raise ValueError(f"unknown AttachmentKind value {value!r}")


class ReceiptStatus(str, Enum):
    QUEUED = "queued"
    HELD = "held"
    LIVE = "live"
    SHIPPED = "shipped"
    UNKNOWN = "unknown"

    @classmethod
    def from_wire(cls, value: str) -> "ReceiptStatus":
        for member in cls:
            if member.value == value:
                return member
        return cls.UNKNOWN


@dataclass(frozen=True)
class Report:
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

    KNOWN_FIELDS = frozenset({"idempotencyKey", "app", "appVersion", "platform", "kind", "reportedAt", "consent", "schemaVersion", "build", "osVersion", "installId", "automatic", "entryPoint", "note", "email", "item", "exception", "stackTrace", "keepPrivate", "trustedDevice", "screenshots", "diagnostics"})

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


REPORT_IDEMPOTENCY_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}$"
REPORT_APP_PATTERN = "^[a-z0-9][a-z0-9-]{0,62}$"
REPORT_APP_VERSION_MAX_LENGTH = 64
REPORT_APP_VERSION_MIN_LENGTH = 1
REPORT_BUILD_MAX_LENGTH = 64
REPORT_OS_VERSION_MAX_LENGTH = 64
REPORT_INSTALL_ID_MAX_LENGTH = 64
REPORT_REPORTED_AT_PATTERN = "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z$"
REPORT_NOTE_MAX_LENGTH = 4000
REPORT_EMAIL_MAX_LENGTH = 254
REPORT_EXCEPTION_MAX_LENGTH = 200
REPORT_STACK_TRACE_MAX_LENGTH = 100000
REPORT_SCREENSHOTS_MAX_ITEMS = 3
REPORT_ITEM_KIND_MAX_LENGTH = 64
REPORT_ITEM_ID_MAX_LENGTH = 200
REPORT_ITEM_TITLE_MAX_LENGTH = 200
SCREENSHOT_PART_NAME_MAX_LENGTH = 200
SCREENSHOT_PART_MIME_TYPE_MAX_LENGTH = 100
ATTACHMENT_UPLOAD_IDEMPOTENCY_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}$"
ATTACHMENT_UPLOAD_REPORT_KEY_PATTERN = "^[A-Za-z0-9._-]{1,128}$"
ATTACHMENT_UPLOAD_APP_PATTERN = "^[a-z0-9][a-z0-9-]{0,62}$"
ACCEPTED_REPLY_ID_MIN_LENGTH = 1
