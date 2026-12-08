import argparse
import json
import re
import sys
import threading
import time
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "server" / "app" / "generated"))

import models_generated as models  # noqa: E402
import protocol_generated as protocol  # noqa: E402

REPORT_ID_PREFIX = "fb_DEV"
ATTACHMENT_ID_PREFIX = "at_DEV"
SHIPPED_VERSION = "1.0.0"
NOTE_PREVIEW = 100
CORS_METHODS = "GET, POST, OPTIONS"
CORS_HEADERS = ", ".join(
    (
        protocol.PROTOCOL_HEADERS_CONTENT_TYPE,
        protocol.PROTOCOL_HEADERS_CONTENT_ENCODING,
        protocol.PROTOCOL_HEADERS_IDEMPOTENCY_KEY,
    )
)
STATUS_PATTERN = re.compile(
    re.escape(protocol.PROTOCOL_PATHS_REPORT_STATUS).replace(re.escape("{id}"), "([^/]+)")
)
BATCH_MAX_ITEMS = 50
PUBLIC_STATUSES = (models.ReceiptStatus.LIVE, models.ReceiptStatus.SHIPPED, models.ReceiptStatus.CLOSED)
UNREADABLE_BODY = (ValueError, TypeError, KeyError, OSError, EOFError, zlib.error)


class BodyTooLarge(Exception):
    pass


def stamp():
    return time.strftime("%H:%M:%S")


def log(line):
    print(f"{stamp()} {line}", flush=True)


def preview(text):
    shown = text.replace("\n", " ")
    if len(shown) > NOTE_PREVIEW:
        shown = shown[:NOTE_PREVIEW] + "..."
    return json.dumps(shown, ensure_ascii=False)


class State:
    def __init__(self, options):
        self.options = options
        self.lock = threading.Lock()
        self.ids_by_key = {}
        self.issue_numbers = {}
        self.private_ids = set()
        self.stored = 0
        self.posts = 0
        if not re.fullmatch(protocol.ISSUE_REFERENCE_PATTERN, self.new_id("report", 1)):
            raise SystemExit("the dev server's report ids no longer match the issue reference pattern")

    def new_id(self, kind, number):
        prefix = REPORT_ID_PREFIX if kind == "report" else ATTACHMENT_ID_PREFIX
        return f"{prefix}{number:03d}"

    def store(self, kind, key, data, private=False):
        existing = self.ids_by_key.get(key)
        if existing is not None:
            return existing, True
        number = self.stored + 1
        identifier = self.new_id(kind, number)
        directory = self.options.save_to
        if directory is not None:
            directory.mkdir(parents=True, exist_ok=True)
            (directory / f"{number:03d}-{kind}.json").write_bytes(data)
        self.stored = number
        self.ids_by_key[key] = identifier
        if kind == "report":
            self.issue_numbers[identifier] = number
            if private:
                self.private_ids.add(identifier)
        return identifier, False

    def knows_report(self, identifier):
        return identifier in self.issue_numbers

    def status_for(self, identifier):
        status = models.ReceiptStatus.from_wire(self.options.status)
        if identifier in self.private_ids and status in (models.ReceiptStatus.LIVE, models.ReceiptStatus.SHIPPED):
            status = models.ReceiptStatus.HELD
        return status


def decode_body(raw, encoding):
    if not (encoding and encoding.strip().lower() == protocol.PROTOCOL_ENCODINGS_GZIP):
        return raw
    limit = protocol.PROTOCOL_LIMITS_DECOMPRESSED_MAX_BYTES
    out = bytearray()
    rest = raw
    while rest:
        stream = zlib.decompressobj(16 + zlib.MAX_WBITS)
        out += stream.decompress(rest, limit - len(out) + 1)
        if len(out) > limit:
            raise BodyTooLarge()
        if not stream.eof:
            raise EOFError("the gzip stream ends too soon")
        rest = stream.unused_data
    return bytes(out)


def is_private(report):
    return report.automatic or report.keep_private or report.kind == models.ReportKind.CRASH


def describe_report(report):
    parts = [
        f"app={report.app} {report.app_version} {report.platform.value}",
        f"kind={report.kind.value}",
    ]
    if report.client_version:
        parts.append(f"client={report.client_version}")
    if report.entry_point is not None:
        parts.append(f"entry={report.entry_point.value}")
    if report.automatic:
        parts.append("automatic")
    if report.note is not None:
        parts.append(f"note={preview(report.note)}")
    parts.append(f"email={'given' if report.email else 'none'}")
    parts.append(
        f"consent(diagnostics={report.consent.diagnostics}, screenshot={report.consent.screenshot})"
    )
    if is_private(report):
        parts.append("private(never public)")
    if report.exception:
        parts.append(f"exception={report.exception}")
    if report.screenshots:
        parts.append(f"inlineScreenshots={len(report.screenshots)}")
    if report.diagnostics is not None:
        parts.append(f"diagnosticsKeys={len(report.diagnostics)}")
    return " ".join(parts)


def describe_attachment(attachment, state):
    parts = [f"kind={attachment.kind.value}", f"reportKey={attachment.report_key}"]
    if attachment.screenshot is not None:
        parts.append(f"screenshot={attachment.screenshot.name} base64Chars={len(attachment.screenshot.base64)}")
    if attachment.diagnostics is not None:
        parts.append(f"diagnosticsKeys={len(attachment.diagnostics)}")
    if attachment.report_key not in state.ids_by_key:
        parts.append("(no report with that key was stored here)")
    return " ".join(parts)


class Handler(BaseHTTPRequestHandler):
    server_version = "audimus-dev-server"

    def log_message(self, *arguments):
        pass

    @property
    def state(self):
        return self.server.state

    def send_cors(self):
        self.send_header("Access-Control-Allow-Origin", "*")

    def reply(self, status, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header(protocol.PROTOCOL_HEADERS_CONTENT_TYPE, protocol.PROTOCOL_MEDIA_TYPES_JSON)
        self.send_header("Content-Length", str(len(body)))
        self.send_cors()
        self.end_headers()
        self.wfile.write(body)

    def reply_unavailable(self):
        body = b"<html><body>Service Unavailable</body></html>"
        self.send_response(503)
        self.send_header(protocol.PROTOCOL_HEADERS_CONTENT_TYPE, "text/html")
        self.send_header("Content-Length", str(len(body)))
        self.send_cors()
        self.end_headers()
        self.wfile.write(body)

    def refuse(self, status, reason, detail=None):
        return self.reply(status, models.RefusalReply(refused=reason, detail=detail).to_dict())

    def fail(self, status, message):
        self.close_connection = True
        return self.reply(status, {"error": message})

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_cors()
        self.send_header("Access-Control-Allow-Methods", CORS_METHODS)
        self.send_header("Access-Control-Allow-Headers", CORS_HEADERS)
        self.end_headers()

    def status_payload(self, identifier):
        state = self.state
        number = state.issue_numbers.get(identifier)
        status = state.status_for(identifier)
        issue_url = issue_number = shipped_in = None
        if status in PUBLIC_STATUSES and identifier not in state.private_ids:
            issue_url = f"https://github.com/{state.options.repo}/issues/{number}"
            issue_number = number
        if status == models.ReceiptStatus.SHIPPED:
            shipped_in = SHIPPED_VERSION
        return status, issue_url, issue_number, shipped_in

    def do_GET(self):
        path = urlsplit(self.path).path
        match = STATUS_PATTERN.fullmatch(path)
        if not match:
            log(f"GET {path} -> 404 (not a route)")
            return self.reply(404, {"error": "not found"})
        identifier = unquote(match.group(1))
        state = self.state
        with state.lock:
            known = state.knows_report(identifier)
            status, issue_url, issue_number, shipped_in = self.status_payload(identifier) if known else (None,) * 4
        if not known:
            log(f"GET {path} -> 404 (no report with that id)")
            return self.reply(404, {"error": "unknown report"})
        reply = models.StatusReply(
            status=status, issue_url=issue_url, issue_number=issue_number, shipped_in=shipped_in
        ).to_dict()
        log(f"GET {path} -> 200 {json.dumps(reply)}")
        return self.reply(200, reply)

    def read_body(self, path):
        if "chunked" in self.headers.get("Transfer-Encoding", "").lower():
            log(f"POST {path} -> 411 (chunked bodies are not accepted, send a Content-Length)")
            self.fail(411, "send a Content-Length; chunked bodies are not accepted")
            return None
        text = self.headers.get("Content-Length", "0").strip()
        try:
            length = int(text)
        except ValueError:
            length = -1
        if length < 0:
            log(f"POST {path} -> 400 (Content-Length {text!r} is not a size)")
            self.fail(400, "the Content-Length is not a size")
            return None
        if length > protocol.PROTOCOL_LIMITS_REQUEST_MAX_BYTES:
            log(f"POST {path} -> 413 refused, {length} bytes is over {protocol.PROTOCOL_LIMITS_REQUEST_MAX_BYTES}")
            self.close_connection = True
            self.refuse(
                413,
                "request too large",
                f"The most this server takes is {protocol.PROTOCOL_LIMITS_REQUEST_MAX_BYTES} bytes.",
            )
            return None
        return self.rfile.read(length)

    def do_POST(self):
        path = urlsplit(self.path).path
        if path == protocol.PROTOCOL_PATHS_REPORTS:
            kind = "report"
        elif path == protocol.PROTOCOL_PATHS_ATTACHMENTS:
            kind = "attachment"
        elif path == protocol.PROTOCOL_PATHS_STATUS_BATCH and not self.state.options.no_batch:
            kind = "batch"
        else:
            log(f"POST {path} -> 404 (not a route)")
            return self.reply(404, {"error": "not found"})

        state = self.state
        key = self.headers.get(protocol.PROTOCOL_HEADERS_IDEMPOTENCY_KEY, "")
        encoding = self.headers.get(protocol.PROTOCOL_HEADERS_CONTENT_ENCODING, "")
        raw = self.read_body(path)
        if raw is None:
            return None

        if kind != "batch":
            with state.lock:
                state.posts += 1
                posts = state.posts
            if posts <= state.options.fail_first:
                log(f"POST {path} key={key} -> 503 (--fail-first, request {posts} of {state.options.fail_first})")
                return self.reply_unavailable()

        try:
            data = decode_body(raw, encoding)
            document = json.loads(data)
            if not isinstance(document, dict):
                raise ValueError("the body must be a JSON object")
            if kind == "report":
                parsed = models.Report.from_dict(document)
            elif kind == "attachment":
                parsed = models.AttachmentUpload.from_dict(document)
            else:
                parsed = models.StatusBatchRequest.from_dict(document)
        except BodyTooLarge:
            log(f"POST {path} key={key} -> 413 refused, the unpacked body is over {protocol.PROTOCOL_LIMITS_DECOMPRESSED_MAX_BYTES}")
            return self.refuse(
                413,
                "unpacked body too large",
                f"The most this server unpacks is {protocol.PROTOCOL_LIMITS_DECOMPRESSED_MAX_BYTES} bytes.",
            )
        except RecursionError:
            log(f"POST {path} key={key} -> 400 (JSON nested too deeply)")
            return self.fail(400, "the JSON is nested too deeply")
        except UNREADABLE_BODY as error:
            log(f"POST {path} key={key} -> 400 refused, unreadable body: {error}")
            return self.refuse(400, "unreadable body", str(error))

        if kind == "batch":
            return self.answer_batch(path, parsed)

        if not key:
            log(f"POST {path} -> 400 refused, no {protocol.PROTOCOL_HEADERS_IDEMPOTENCY_KEY} header")
            return self.refuse(400, "missing idempotency key")

        if state.options.refuse is not None:
            log(f"POST {path} key={key} -> 422 refused (--refuse {state.options.refuse!r})")
            return self.refuse(422, state.options.refuse, "The dev server was started with --refuse.")

        try:
            with state.lock:
                identifier, duplicate = state.store(
                    kind, key, data, private=kind == "report" and is_private(parsed)
                )
                summary = describe_report(parsed) if kind == "report" else describe_attachment(parsed, state)
        except OSError as error:
            log(f"POST {path} key={key} -> 500 (could not write to --save-to: {error}; nothing was recorded)")
            return self.fail(500, "the dev server could not save the body")
        warning = "" if parsed.idempotency_key == key else " WARNING body key differs from the header"
        status = 200 if duplicate else 201
        log(
            f"POST {path} key={key} -> {status} id={identifier}{' DUPLICATE' if duplicate else ''}"
            f" | {summary} | bytes={len(raw)}->{len(data)}"
            f"{' gzip' if len(raw) != len(data) else ''}{warning}"
        )
        return self.reply(status, models.AcceptedReply(id=identifier, duplicate=duplicate).to_dict())

    def answer_batch(self, path, asked):
        state = self.state
        if len(asked.reports) > BATCH_MAX_ITEMS:
            log(f"POST {path} -> 400 refused, {len(asked.reports)} reports is over {BATCH_MAX_ITEMS}")
            return self.refuse(400, "too many reports", f"Ask about at most {BATCH_MAX_ITEMS} at a time.")
        entries = []
        with state.lock:
            for query in asked.reports:
                if not state.knows_report(query.id):
                    continue
                status, issue_url, issue_number, shipped_in = self.status_payload(query.id)
                entries.append(
                    models.StatusBatchEntry(
                        id=query.id,
                        status=status,
                        issue_url=issue_url,
                        issue_number=issue_number,
                        shipped_in=shipped_in,
                    )
                )
        reply = models.StatusBatchReply(statuses=entries).to_dict()
        log(f"POST {path} -> 200 asked={len(asked.reports)} known={len(entries)}")
        return self.reply(200, reply)


def parse_options(arguments):
    parser = argparse.ArgumentParser(
        description="A small in-memory server for the Audimus client protocol, for trying a client by hand. "
        "It has no authentication and no limits beyond the protocol's, so keep it on loopback."
    )
    parser.add_argument("--host", default="127.0.0.1", help="address to listen on (default %(default)s)")
    parser.add_argument("--port", type=int, default=8787, help="port to listen on (default %(default)s)")
    parser.add_argument(
        "--status",
        choices=[member.value for member in models.ReceiptStatus],
        default=models.ReceiptStatus.LIVE.value,
        help="what the status of every stored report says (default %(default)s). "
        "Automatic, crash and keep-private reports are held instead of live or shipped, because a server never posts them",
    )
    parser.add_argument(
        "--repo",
        default="example-org/example-app",
        help="the repository named in the issue links of live, shipped and closed reports (default %(default)s)",
    )
    parser.add_argument("--save-to", type=Path, default=None, help="also write each stored body to a file in this folder")
    parser.add_argument(
        "--fail-first",
        type=int,
        default=0,
        help="answer the first N posts with an HTML 503, to watch a client retry (default %(default)s)",
    )
    parser.add_argument(
        "--refuse",
        metavar="REASON",
        default=None,
        help="refuse every readable post with this reason, as a JSON refusal",
    )
    parser.add_argument(
        "--no-batch",
        action="store_true",
        help="answer the batch status route with a 404, to watch a client fall back to one request a report",
    )
    return parser.parse_args(arguments)


def main():
    options = parse_options(sys.argv[1:])
    server = ThreadingHTTPServer((options.host, options.port), Handler)
    server.state = State(options)
    log(f"listening on http://{options.host}:{options.port}  status={options.status}  repo={options.repo}")
    log(f"stored reports are kept in memory{f' and written to {options.save_to}' if options.save_to else ''}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        log("stopped")
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
