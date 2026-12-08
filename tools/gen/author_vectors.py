import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import reference as ref

OUT = HERE.parent.parent / "contract" / "conformance" / "vectors"
models = ref.load_generated_models()

KEY = "ak_0123456789abcdefghjkmnpqrs"
KEY2 = "ak_7k2m9q4x8d3a0123456789abcd"


def write(name, data):
    (OUT / name).write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


minimal = {
    "idempotencyKey": KEY,
    "app": "example-app",
    "appVersion": "1.2.3",
    "platform": "android",
    "kind": "feedback",
    "reportedAt": "2026-12-04T10:00:00Z",
    "note": "Love the new lessons \U0001F389",
    "consent": {"diagnostics": False, "screenshot": False},
}
full = {
    "schemaVersion": 1,
    "idempotencyKey": KEY2,
    "app": "example-app",
    "appVersion": "2.0.0",
    "build": "204",
    "platform": "web",
    "osVersion": "Safari 19",
    "installId": "inst_abc123",
    "kind": "crash",
    "automatic": False,
    "entryPoint": "item",
    "reportedAt": "2026-12-04T11:30:15Z",
    "note": 'Line one\nLine "two" with a backslash \\ and a tab\t.',
    "email": "person@example.com",
    "item": {"kind": "piece", "id": "p-42", "title": "Gran Vals", "futureItemField": 7},
    "exception": "RangeError",
    "stackTrace": "RangeError (index): Invalid value\n#0 main (file:///app/main.dart:10:3)\u0001",
    "consent": {"diagnostics": True, "screenshot": False},
    "keepPrivate": True,
    "trustedDevice": True,
    "diagnostics": {"z": 1, "a": {"nested": [1, 2, None]}},
    "futureTopLevel": {"b": 2, "a": 1},
}
unknown_values = {
    "idempotencyKey": KEY,
    "app": "example-app",
    "appVersion": "1.0.0",
    "platform": "smartfridge",
    "kind": "feedback",
    "entryPoint": "somewhere-new",
    "reportedAt": "2026-12-04T10:00:00Z",
    "consent": {"diagnostics": False, "screenshot": False},
}
with_inline_screenshot = {
    "idempotencyKey": KEY,
    "app": "example-app",
    "appVersion": "1.0.0",
    "platform": "ios",
    "kind": "diagnostics",
    "reportedAt": "2026-12-04T10:00:00Z",
    "consent": {"diagnostics": True, "screenshot": True},
    "screenshots": [{"name": "a.jpg", "mimeType": "image/jpeg", "width": 10, "height": 20, "base64": "AAAA"}],
}

escaping = {
    "idempotencyKey": KEY,
    "app": "example-app",
    "appVersion": "1.0.0",
    "platform": "desktop",
    "kind": "crash",
    "reportedAt": "2026-12-04T10:00:00Z",
    "consent": {"diagnostics": True, "screenshot": False},
    "stackTrace": "a\u0008b\u000bc\u000cd\u001fe\u007ff g",
    "diagnostics": {
        "\U0001F600": 1,
        "～": 2,
        "z": 3,
        "Z": 4,
        "é": 5,
        "quote\"key": "back\\slash",
    },
}

report_cases = [
    ("a plain note gets the defaults filled in", minimal),
    ("control characters are escaped in lower-case and keys sort by code point", escaping),
    ("every field, odd characters and unknown fields are kept", full),
    ("unknown platform and entry point values fall back to other", unknown_values),
    ("an inline screenshot is written in order", with_inline_screenshot),
    (
        "a client version is kept and numbers in unknown fields are written in their shortest form",
        {
            "idempotencyKey": KEY,
            "app": "example-app",
            "appVersion": "1.2.3",
            "platform": "android",
            "kind": "feedback",
            "reportedAt": "2026-12-04T10:00:00Z",
            "note": "Hello",
            "clientVersion": "audimus-dart/0.2.0",
            "consent": {"diagnostics": False, "screenshot": False},
            "futureTopLevel": {"score": -2.25, "ratio": 0.5},
        },
    ),
]
attachment_cases = [
    (
        "a screenshot attachment",
        {
            "idempotencyKey": KEY + ".s1",
            "reportKey": KEY,
            "app": "example-app",
            "kind": "screenshot",
            "screenshot": {
                "name": "screen-1.jpg",
                "mimeType": "image/jpeg",
                "width": 1080,
                "height": 2400,
                "base64": "/9j/4AAQ",
            },
        },
    ),
    (
        "a diagnostics attachment keeps its opaque body",
        {
            "idempotencyKey": KEY + ".d",
            "reportKey": KEY,
            "app": "example-app",
            "kind": "diagnostics",
            "diagnostics": {"log": ["a", "b"], "counts": {"x": 1}},
            "futureField": True,
        },
    ),
    (
        "numbers in diagnostics are written in their shortest form",
        {
            "idempotencyKey": KEY + ".d",
            "reportKey": KEY,
            "app": "example-app",
            "kind": "diagnostics",
            "diagnostics": {"battery": 0.82, "load": 100.0, "offset": -0.0, "peak": 1e21, "ratio": 1e-7, "count": 3},
        },
    ),
]

envelope = {
    "reports": [
        {
            "name": name,
            "input": data,
            "canonical": ref.canonical_json(models.Report.from_dict(data).to_dict()),
        }
        for name, data in report_cases
    ],
    "attachments": [
        {
            "name": name,
            "input": data,
            "canonical": ref.canonical_json(models.AttachmentUpload.from_dict(data).to_dict()),
        }
        for name, data in attachment_cases
    ],
    "requests": [
        {
            "name": "a report is posted as JSON with its key",
            "path": "/v1/reports",
            "key": KEY,
            "headers": {"Content-Type": "application/json", "Idempotency-Key": KEY},
        },
        {
            "name": "an attachment keeps its own key",
            "path": "/v1/attachments",
            "key": KEY + ".s1",
            "headers": {"Content-Type": "application/json", "Idempotency-Key": KEY + ".s1"},
        },
    ],
}
write("envelope.json", envelope)

title_inputs = [
    ("a short note is its own title", "Love the new lessons"),
    ("only the first line is used", "First line\nSecond line"),
    ("leading blank lines are skipped and spaces collapse", "\n\n   Hello   there \t friend  \nmore"),
    ("a Windows line break ends the line", "One\r\nTwo"),
    ("an old Mac line break ends the line", "Alpha\rBeta"),
    ("only whitespace gets the fallback", "  \n\t \n"),
    ("an empty note gets the fallback", ""),
    ("a long first line is cut with an ellipsis", "word " * 30),
    ("a cut that lands on a space is trimmed", "x" * 78 + " " + "y" * 30),
    ("a surrogate pair is never split", "a" * 78 + "\U0001F389\U0001F389\U0001F389"),
    ("an emoji at the start is kept", "\U0001F389 Party"),
    ("exactly eighty characters is not cut", "b" * 80),
    ("eighty one characters is cut", "c" * 81),
]
write(
    "title.json",
    {"cases": [{"name": n, "note": note, "title": ref.title_from_note(note)} for n, note in title_inputs]},
)

keys = {
    "valid": [
        KEY,
        KEY2 + ".s1",
        KEY2 + ".d",
        "n-20261204T101500-abcd1234",
        "A",
        "a" * 128,
    ],
    "invalid": ["", "has space", "slash/key", "emoji\U0001F389", "a" * 129, "tab\there", "newline\n", "café"],
    "derived": [
        {"name": "first screenshot", "parent": KEY, "screenshot": 1, "key": KEY + ".s1"},
        {"name": "third screenshot", "parent": KEY, "screenshot": 3, "key": KEY + ".s3"},
        {"name": "diagnostics", "parent": KEY, "diagnostics": True, "key": KEY + ".d"},
    ],
}
write("keys.json", keys)

issue_inputs = [
    (
        "a note with a reference",
        {"note": "The Welsh lessons are great", "app": "example-app", "appVersion": "1.2.3", "platform": "android"},
        "fb_7K2M9Q",
    ),
    (
        "a note about an item uses its title",
        {
            "note": "This piece is too fast",
            "app": "example-app",
            "appVersion": "2.0.0",
            "platform": "web",
            "item": {"kind": "piece", "id": "p-42", "title": "Gran Vals"},
        },
        "fb_AB12CD",
    ),
    (
        "an item with no title falls back to its id",
        {
            "note": "Cannot play this",
            "app": "example-app",
            "appVersion": "2.0.0",
            "platform": "ios",
            "item": {"kind": "video", "id": "v-9"},
        },
        "fb_ZZ99YY",
    ),
    (
        "an empty item adds nothing",
        {
            "note": "Hello",
            "app": "example-app",
            "appVersion": "1.0.0",
            "platform": "desktop",
            "item": {"kind": "piece"},
        },
        "fb_000000",
    ),
    (
        "braces in the note are left alone",
        {"note": "Use {ref} and {app} please", "app": "example-app", "appVersion": "1.0.0", "platform": "other"},
        "fb_BRACE1",
    ),
    (
        "a multi line note is trimmed but not changed inside",
        {
            "note": "\n  First\n\nSecond line\n\n",
            "app": "example-app",
            "appVersion": "1.0.0",
            "platform": "android",
        },
        "fb_LINES1",
    ),
    (
        "no reference for a post made under the person's own account",
        {"note": "Posted by me", "app": "example-app", "appVersion": "1.0.0", "platform": "web"},
        None,
    ),
]
write(
    "issue.json",
    {
        "cases": [
            {
                "name": n,
                "public": public,
                "ref": reference_value,
                "title": ref.title_from_note(public["note"]),
                "body": ref.issue_body(public, reference_value),
            }
            for n, public, reference_value in issue_inputs
        ]
    },
)

url_inputs = [
    (
        "a short note",
        "example-org/example-app",
        {"note": "Love it", "app": "example-app", "appVersion": "1.2.3", "platform": "android"},
        None,
    ),
    (
        "spaces, an emoji, a newline and a quote are encoded",
        "example-org/example-app",
        {
            "note": "It's great \U0001F389\nSecond line & more = fun",
            "app": "example-app",
            "appVersion": "1.2.3",
            "platform": "web",
        },
        None,
    ),
    (
        "an item is named in the facts line",
        "example-org/example-app",
        {
            "note": "Too fast",
            "app": "example-app",
            "appVersion": "2.0.0",
            "platform": "web",
            "item": {"title": "Gran Vals"},
        },
        None,
    ),
    (
        "a long note is cut so the whole link fits",
        "example-org/example-app",
        {
            "note": "This note goes on and on and on, far longer than a link should hold. " * 6,
            "app": "example-app",
            "appVersion": "1.2.3",
            "platform": "android",
        },
        400,
    ),
    (
        "a long note of accented letters is cut on a whole character",
        "example-org/example-app",
        {"note": "éàü" * 80, "app": "example-app", "appVersion": "1.2.3", "platform": "ios"},
        300,
    ),
    (
        "a long Mandarin note is cut on a whole character, title included",
        "example-org/example-app",
        {"note": "你好世界很高兴见到你" * 30, "app": "example-app", "appVersion": "1.2.3", "platform": "web"},
        300,
    ),
    (
        "an emoji heavy first line is cut without splitting a surrogate pair",
        "example-org/example-app",
        {"note": "\U0001F389\U0001F680\U0001F600" * 40, "app": "example-app", "appVersion": "1.2.3", "platform": "android"},
        300,
    ),
    (
        "a short title and a long emoji body cut only the body",
        "example-org/example-app",
        {
            "note": "Great app\n" + "\U0001F389\U0001F680\U0001F600" * 40,
            "app": "example-app",
            "appVersion": "1.2.3",
            "platform": "android",
        },
        300,
    ),
    (
        "a limit too small for any note returns the bare new issue link",
        "example-org/example-app",
        {"note": "Too fast", "app": "example-app", "appVersion": "2.0.0", "platform": "web"},
        60,
    ),
]
cases = []
for n, repo, public, limit in url_inputs:
    effective = limit or ref.PROTOCOL["github"]["maxUrlLength"]
    case = {"name": n, "repo": repo, "public": public}
    if limit:
        case["maxUrlLength"] = limit
    case["url"] = ref.github_url(repo, public, effective)
    cases.append(case)
write("github_url.json", {"cases": cases})

name_inputs = [
    ("the machine id is used when there is no display name", {"app": "example-app"}, "StateError"),
    ("a display name replaces the machine id", {"app": "example-app", "displayName": "Example App"}, "StateError"),
    ("an empty display name falls back to the machine id", {"app": "example-app", "displayName": ""}, "StateError"),
    ("a blank display name falls back to the machine id", {"app": "example-app", "displayName": "  \t"}, "StateError"),
    (
        "a display name is trimmed",
        {"app": "example-app", "displayName": "  Example App \n"},
        "StateError",
    ),
    (
        "a display name that looks like a placeholder is not filled again",
        {"app": "example-app", "displayName": "Odd {errorType} {app}"},
        "StateError",
    ),
    (
        "a display name may use any script",
        {"app": "example-app", "displayName": "例のアプリ"},
        "FormatException",
    ),
]
write(
    "app_name.json",
    {
        "cases": [
            {
                "name": n,
                "config": config,
                "errorType": error_type,
                "appName": ref.app_name(config),
                "sheetTitle": ref.sheet_title(config),
                "crashTitle": ref.crash_title(config),
                "crashPrefill": ref.crash_prefill(config, error_type),
                "supportLabel": ref.support_label(config),
                "supportHint": ref.support_hint(config),
            }
            for n, config, error_type in name_inputs
        ]
    },
)

support_inputs = [
    ("no value", None),
    ("an empty string", ""),
    ("only spaces", "   "),
    ("a valid page", "https://ko-fi.com/example-org"),
    ("a valid page with no path", "https://ko-fi.com"),
    ("a valid page with a query and a fragment", "https://ko-fi.com/example-org?ref=app#top"),
    ("a valid page with a port", "https://support.example.org:8443/page"),
    ("an at sign in the path is fine", "https://support.example.org/@example-org"),
    ("surrounding whitespace is trimmed", " \t https://ko-fi.com/example-org \r\n"),
    ("an upper case scheme is accepted", "HTTPS://ko-fi.com/example-org"),
    ("a mixed case scheme is accepted", "HtTpS://ko-fi.com/example-org"),
    ("an upper case host is lower cased", "https://Ko-Fi.COM/Example-Org"),
    ("plain http is refused", "http://ko-fi.com/example-org"),
    ("an upper case plain http is refused", "HTTP://ko-fi.com/example-org"),
    ("a javascript link is refused", "javascript:alert(1)"),
    ("a data link is refused", "data:text/html,hello"),
    ("an intent link is refused", "intent://support#Intent;scheme=https;end"),
    ("a bare host with no scheme is refused", "ko-fi.com/example-org"),
    ("a protocol relative link is refused", "//ko-fi.com/example-org"),
    ("https with no slashes is refused", "https:ko-fi.com/example-org"),
    ("https and nothing else is refused", "https://"),
    ("an empty host is refused", "https:///example-org"),
    ("a port with no host is refused", "https://:443/page"),
    ("credentials are refused", "https://user:secret@ko-fi.com/example-org"),
    ("a user name is refused", "https://user@ko-fi.com/example-org"),
    ("an empty user name is refused", "https://@ko-fi.com/example-org"),
    ("a look alike host behind credentials is refused", "https://ko-fi.com@example.org/page"),
    ("a port that is not a number is refused", "https://ko-fi.com:abc/page"),
    ("a port that is too long is refused", "https://ko-fi.com:123456/page"),
    ("an empty port is refused", "https://ko-fi.com:/page"),
    ("a backslash in the host is refused", "https://ko-fi.com\\@example.org/page"),
    ("an address in brackets is refused", "https://[::1]/page"),
    ("a space inside is refused", "https://ko-fi.com/example org"),
    ("a control character inside is refused", "https://ko-fi.com/example\u0007org"),
    ("a leading no-break space is not trimmed and is refused", " https://ko-fi.com/example-org"),
    ("a host starting with a dot is refused", "https://.example.org/page"),
    ("another scheme is refused", "ftp://ko-fi.com/example-org"),
    ("words are refused", "not a link at all"),
]
write(
    "support_link.json",
    {"cases": [{"name": n, "input": value, "expect": ref.support_link(value)} for n, value in support_inputs]},
)

split_inputs = [
    ("a plain emoji", "\U0001F64F Thank you"),
    ("a zero width joiner sequence", "\U0001F9D1‍\U0001F4BB Developer notes"),
    (
        "a tag flag",
        "\U0001F3F4\U000E0067\U000E0062\U000E0077\U000E006C\U000E0073\U000E007F Cymru",
    ),
    ("a regional indicator flag", "\U0001F1EC\U0001F1E7 United Kingdom"),
    ("a keycap with a variation selector", "1️⃣ First step"),
    ("a keycap without a variation selector", "#⃣ Hash"),
    ("a symbol with a variation selector", "✏️ Your note"),
    ("a symbol that is an emoji by default", "✅ Saved"),
    ("a skin tone modifier", "\U0001F44D\U0001F3FD Nice"),
    ("no emoji", "Plain words here"),
    ("Mandarin with no emoji", "你好 世界"),
    ("a symbol without a variation selector is not an emoji", "✏ Your note"),
    ("no space after the emoji", "✅Saved"),
    ("an emoji on its own", "✅"),
    ("letters stuck to the emoji", "✅x then words"),
    ("a leading space", " ✅ Saved"),
    ("a second space is kept in the text", "✅  Saved"),
    ("nothing after the space", "✅ "),
    ("an empty string", ""),
    ("a digit that is not a keycap", "1 First step"),
]
write(
    "emoji_split.json",
    {"cases": [{"name": n, "input": text, "expect": ref.split_leading_emoji(text)} for n, text in split_inputs]},
)

html_page = "<html><head><title>Sign in</title></head><body>Please sign in</body></html>"
class_inputs = [
    ("202 with an id is accepted", 202, '{"id":"20261204T101500-ab12cd34"}'),
    ("a repeat is accepted and flagged", 202, '{"id":"20261204T101500-ab12cd34","duplicate":true}'),
    ("200 with an id is accepted", 200, '{"id":"r1"}'),
    ("a sign in page answering 200 is not ours", 200, html_page),
    ("200 with no id is not ours", 200, '{"ok":true}'),
    ("200 with an empty id is not ours", 200, '{"id":""}'),
    ("200 with a number for an id is not ours", 200, '{"id":123}'),
    ("an empty 200 is not ours", 200, ""),
    ("404 from a server that does not know the route", 404, html_page),
    ("404 is never final even as JSON", 404, '{"refused":"unknown report"}'),
    ("a JSON refusal at 400 is final", 400, '{"refused":"note too long"}'),
    ("a JSON refusal at 413 is final", 413, '{"refused":"too large"}'),
    ("a JSON refusal at 401 is final", 401, '{"refused":"not allowed"}'),
    ("an HTML 400 is not final", 400, html_page),
    ("an HTML 413 from a proxy is not final", 413, "<html>413 Request Entity Too Large</html>"),
    ("a 400 whose refusal is not a string is not final", 400, '{"refused":true}'),
    ("a 400 JSON list is not final", 400, '[{"refused":"x"}]'),
    ("429 is never final even as JSON", 429, '{"refused":"slow down"}'),
    ("408 is never final", 408, '{"refused":"timeout"}'),
    ("a 500 JSON refusal is not final", 500, '{"refused":"boom"}'),
    ("a 503 page is not final", 503, "<html>Service Unavailable</html>"),
    ("a redirect is not final", 302, ""),
    ("a 301 with a body is not final", 301, '{"id":"r1"}'),
]
write(
    "classification.json",
    {
        "cases": [
            {"name": n, "status": status, "body": body, "expect": ref.classify(status, body)}
            for n, status, body in class_inputs
        ]
    },
)

write(
    "budget.json",
    {
        "timeouts": [
            {"bytes": b, "seconds": ref.timeout_seconds(b)}
            for b in (0, 1000, 61440, 61441, 150000, 1500000)
        ],
        "backoff": [{"attempts": a, "seconds": ref.backoff_seconds(a)} for a in (0, 1, 2, 3, 4, 10, 11, 30)],
    },
)

number_inputs = [
    ("zero", 0, "0"),
    ("a positive integer", 42, "42"),
    ("a negative integer", -17, "-17"),
    ("the largest safe integer", 9007199254740991, "9007199254740991"),
    ("the smallest safe integer", -9007199254740991, "-9007199254740991"),
    ("a fraction", 0.82, "0.82"),
    ("a negative fraction", -0.5, "-0.5"),
    ("a whole number written with a fraction has no point", 100.0, "100"),
    ("three point nought is three", 3.0, "3"),
    ("negative zero is zero", -0.0, "0"),
    ("a tenth", 0.1, "0.1"),
    ("a sum that is not exact keeps all its digits", 0.30000000000000004, "0.30000000000000004"),
    ("digits on both sides of the point", 123456.789, "123456.789"),
    ("a value just above one", 1.0000000000000002, "1.0000000000000002"),
    ("ten to the sixteen is written in full", 1e16, "10000000000000000"),
    ("ten to the twenty is written in full", 1e20, "100000000000000000000"),
    ("digits that stop short of the point are padded with zeros", 1.2345678901234568e20, "123456789012345680000"),
    ("two to the sixty is a double and is written in full", 1.152921504606847e18, "1152921504606847000"),
    ("a whole double just past the safe range is written in full", 9007199254740992.0, "9007199254740992"),
    ("ten to the twenty-one has an exponent", 1e21, "1e+21"),
    ("a large value with several digits has an exponent", 1.5e300, "1.5e+300"),
    ("the largest double", 1.7976931348623157e308, "1.7976931348623157e+308"),
    ("a millionth is a plain decimal", 0.000001, "0.000001"),
    ("a ten millionth has an exponent", 1e-7, "1e-7"),
    ("a small value with several digits has an exponent", 2.5e-7, "2.5e-7"),
    ("the smallest double", 5e-324, "5e-324"),
]
for name, value, wanted in number_inputs:
    if ref.canonical_json(value) != wanted:
        raise SystemExit(f"number {name}: the reference wrote {ref.canonical_json(value)!r}, not {wanted!r}")
write(
    "numbers.json",
    {
        "cases": [{"name": n, "input": value, "canonical": wanted} for n, value, wanted in number_inputs],
        "rejected": ["nan", "infinity", "negativeInfinity", "integerTooLarge", "integerTooSmall"],
    },
)

endpoint_inputs = [
    ("an https address is ready", "https://feedback.example.net"),
    ("an https address with a port and a path is ready", "https://feedback.example.net:8443/api"),
    ("the scheme is read in any letter case", "HTTPS://Feedback.Example.net"),
    ("surrounding whitespace is ignored", "  https://feedback.example.net \n"),
    ("plain http to localhost is ready for development", "http://localhost:8787"),
    ("plain http to 127.0.0.1 is ready for development", "http://127.0.0.1:8787"),
    ("plain http to a development host is read in any letter case", "http://LocalHost"),
    ("plain http to any other host is insecure", "http://feedback.example.net"),
    ("plain http to an emulator address is insecure", "http://10.0.2.2:8787"),
    ("an empty address is not configured", ""),
    ("an absent address is not configured", None),
    ("whitespace alone is not configured", " \t "),
    ("an address with no scheme is invalid", "feedback.example.net"),
    ("another scheme is invalid", "ftp://feedback.example.net"),
    ("an https address with no host is invalid", "https://"),
    ("an address with a space in it is invalid", "https://feedback.example.net/a b"),
    ("an address whose host is only a port is invalid", "https://:8443"),
    ("a query string is invalid", "https://feedback.example.net?key=1"),
    ("a query string after a path is invalid", "https://feedback.example.net/api?key=1"),
    ("a fragment is invalid", "https://feedback.example.net/api#top"),
    ("a development host with a query string is invalid", "http://localhost:8787/?key=1"),
    ("the highest port is ready", "https://feedback.example.net:65535"),
    ("the lowest port is ready", "https://feedback.example.net:1"),
    ("port zero is invalid", "https://feedback.example.net:0"),
    ("a port above the highest is invalid", "https://feedback.example.net:65536"),
    ("a five digit port far above the highest is invalid", "https://feedback.example.net:99999"),
    ("a colon with no port is invalid", "https://feedback.example.net:"),
    ("port zero on a development host is invalid", "http://localhost:0"),
]
write(
    "endpoint.json",
    {"cases": [{"name": n, "input": value, "status": ref.endpoint_status(value)} for n, value in endpoint_inputs]},
)
print("vectors written")
