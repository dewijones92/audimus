import importlib.util
import json
import re
import sys
from pathlib import Path
from urllib.parse import quote

from emoji import split_leading_emoji
from model import ISSUE_PATH, PROTOCOL_PATH, ROOT, load_json

VECTORS = ROOT / "contract" / "conformance" / "vectors"
GENERATED_MODELS = ROOT / "server" / "app" / "generated" / "models_generated.py"

PROTOCOL = load_json(PROTOCOL_PATH)
ISSUE = load_json(ISSUE_PATH)
WORDING = load_json(ROOT / "contract" / "strings" / "sheet.en.json")
ASCII_WHITESPACE = " \t\r\n\f\v"
URL_SAFE = "!*'()"
PLACEHOLDER = re.compile(r"\{([A-Za-z0-9_]+)\}")
KEY_PATTERN = re.compile(r"^[A-Za-z0-9._-]{1,128}$")


def format_float(value):
    if value != value or value in (float("inf"), float("-inf")):
        raise ValueError("canonical JSON cannot hold NaN or infinity")
    if value == 0:
        return "0"
    sign = "-" if value < 0 else ""
    mantissa, _, exponent = repr(abs(value)).partition("e")
    whole, _, fraction = mantissa.partition(".")
    joined = whole + fraction
    digits = joined.lstrip("0")
    point = len(whole) + int(exponent or 0) - (len(joined) - len(digits))
    digits = digits.rstrip("0")
    count = len(digits)
    large = PROTOCOL["canonicalJson"]["largeExponent"]
    small = PROTOCOL["canonicalJson"]["smallExponent"]
    if count <= point <= large:
        text = digits + "0" * (point - count)
    elif 0 < point <= large:
        text = digits[:point] + "." + digits[point:]
    elif small < point <= 0:
        text = "0." + "0" * -point + digits
    else:
        shown = point - 1
        tail = f"e{'+' if shown >= 0 else '-'}{abs(shown)}"
        text = digits + tail if count == 1 else digits[0] + "." + digits[1:] + tail
    return sign + text


def canonical_json(value):
    if value is None:
        return "null"
    if value is True:
        return "true"
    if value is False:
        return "false"
    if isinstance(value, int):
        if abs(value) > PROTOCOL["canonicalJson"]["maxSafeInteger"]:
            raise ValueError("canonical JSON cannot hold an integer beyond the safe range")
        return str(value)
    if isinstance(value, float):
        return format_float(value)
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, (list, tuple)):
        return "[" + ",".join(canonical_json(item) for item in value) + "]"
    if isinstance(value, dict):
        if not all(isinstance(key, str) for key in value):
            raise ValueError("canonical JSON keys must be strings")
        return "{" + ",".join(f"{json.dumps(key, ensure_ascii=False)}:{canonical_json(value[key])}" for key in sorted(value)) + "}"
    raise ValueError(f"canonical JSON cannot hold {type(value).__name__}")


def rejected_number(name):
    return {
        "nan": float("nan"),
        "infinity": float("inf"),
        "negativeInfinity": float("-inf"),
        "integerTooLarge": PROTOCOL["canonicalJson"]["maxSafeInteger"] + 1,
        "integerTooSmall": -PROTOCOL["canonicalJson"]["maxSafeInteger"] - 1,
    }[name]


def endpoint_status(configured):
    value = trim_ascii(configured or "")
    if not value:
        return "notConfigured"
    secure = PROTOCOL["supportLink"]["prefix"]
    development = PROTOCOL["endpoint"]["devPrefix"]
    lowered = value.lower()
    if lowered.startswith(secure):
        return "ready" if endpoint_host(value[len(secure) :]) is not None else "invalid"
    if lowered.startswith(development):
        host = endpoint_host(value[len(development) :])
        if host is None:
            return "invalid"
        return "ready" if host.lower() in PROTOCOL["endpoint"]["devHosts"].split(",") else "insecure"
    return "invalid"


def endpoint_host(remainder):
    match = re.fullmatch(PROTOCOL["endpoint"]["remainderPattern"], remainder)
    if not match:
        return None
    port = match.group(3)
    if port is not None and not PROTOCOL["endpoint"]["portMin"] <= int(port) <= PROTOCOL["endpoint"]["portMax"]:
        return None
    return match.group(1)


def trim_ascii(text):
    return text.strip(ASCII_WHITESPACE)


def trim_ascii_end(text):
    return text.rstrip(ASCII_WHITESPACE)


def fill(template, values):
    return PLACEHOLDER.sub(lambda match: values.get(match.group(1), match.group(0)), template)


def title_from_note(note):
    for line in re.split(r"\r\n|\r|\n", note):
        collapsed = trim_ascii(re.sub(r"[ \t\f\v]+", " ", line))
        if collapsed:
            return fit_title(collapsed)
    return ISSUE["titleFallback"]


def fit_title(text):
    limit = ISSUE["titleMaxLength"]
    ellipsis = ISSUE["ellipsis"]
    if len(text) <= limit:
        return text
    return trim_ascii_end(text[: limit - len(ellipsis)]) + ellipsis


def item_label(item):
    if not item:
        return None
    return item.get("title") or item.get("id") or None


def facts_line(public):
    values = {
        "app": public["app"],
        "appVersion": public["appVersion"],
        "platform": public["platform"],
    }
    line = fill(ISSUE["facts"], values)
    label = item_label(public.get("item"))
    if label:
        line += fill(ISSUE["factsItem"], {"item": label})
    return line


def issue_body(public, ref):
    values = {"note": trim_ascii(public["note"]), "facts": facts_line(public)}
    if ref is None:
        return fill(ISSUE["bodyWithoutReference"], values)
    values["reference"] = fill(ISSUE["reference"], {"ref": ref})
    return fill(ISSUE["bodyWithReference"], values)


def app_name(config):
    display = trim_ascii(config.get("displayName") or "")
    return display or config["app"]


def crash_prefill(config, error_type):
    template = WORDING["strings"]["crash"]["prefill"]
    return fill(template, {"app": app_name(config), "errorType": error_type})


def sheet_title(config):
    return fill(WORDING["strings"]["sheet"]["title"], {"app": app_name(config)})


def crash_title(config):
    return fill(WORDING["strings"]["crash"]["title"], {"app": app_name(config)})


def support_link(configured):
    unusable = {"usable": False, "host": None}
    if configured is None:
        return unusable
    value = trim_ascii(configured)
    prefix = PROTOCOL["supportLink"]["prefix"]
    if value[: len(prefix)].lower() != prefix:
        return unusable
    match = re.fullmatch(PROTOCOL["supportLink"]["remainderPattern"], value[len(prefix) :])
    if not match:
        return unusable
    return {"usable": True, "host": match.group(1).lower()}


def support_label(config):
    return fill(WORDING["strings"]["support"]["label"], {"app": app_name(config)})


def support_hint(config):
    return fill(WORDING["tips"]["support"]["opensInBrowser"], {"app": app_name(config)})


def github_url(repo, public, max_length):
    base = fill(PROTOCOL["github"]["newIssueUrl"], {"repo": repo})
    title = title_from_note(public["note"])
    note = trim_ascii(public["note"])

    def url_for(title_text, note_text):
        body = issue_body(dict(public, note=note_text), None)
        github = PROTOCOL["github"]
        return (
            f"{base}?{github['titleParam']}={quote(title_text, safe=URL_SAFE)}"
            f"&{github['bodyParam']}={quote(body, safe=URL_SAFE)}"
        )

    def cut(text, count):
        return trim_ascii_end(text[:count]) + ISSUE["ellipsis"]

    def largest_fitting(limit, fits):
        low, high = 0, limit
        while low < high:
            middle = (low + high + 1) // 2
            if fits(middle):
                low = middle
            else:
                high = middle - 1
        return low

    full = url_for(title, note)
    if len(full) <= max_length:
        return full

    if len(url_for(title, cut(note, 0))) <= max_length:
        kept = largest_fitting(len(note), lambda count: len(url_for(title, cut(note, count))) <= max_length)
        return url_for(title, cut(note, kept))

    bare_note = cut(note, 0)
    if len(url_for(cut(title, 0), bare_note)) > max_length:
        return base

    kept = largest_fitting(len(title), lambda count: len(url_for(cut(title, count), bare_note)) <= max_length)
    return url_for(cut(title, kept), bare_note)


def timeout_seconds(size):
    timeout = PROTOCOL["timeout"]
    seconds = timeout["baseSeconds"] + -(-size // timeout["bytesPerSecond"])
    return max(timeout["minSeconds"], min(timeout["maxSeconds"], seconds))


def backoff_seconds(attempts):
    retry = PROTOCOL["retry"]
    exponent = max(0, min(attempts - 1, 20))
    return min(retry["backoffMaxSeconds"], retry["backoffBaseSeconds"] * (1 << exponent))


def screenshot_key(parent, number):
    return f"{parent}{PROTOCOL['idempotencyKey']['screenshotSuffix']}{number}"


def diagnostics_key(parent):
    return f"{parent}{PROTOCOL['idempotencyKey']['diagnosticsSuffix']}"


def json_object(text):
    try:
        value = json.loads(text)
    except ValueError:
        return None
    return value if isinstance(value, dict) else None


def classify(status, body):
    parsed = json_object(body)
    never_final = PROTOCOL["refusal"]["neverFinalStatuses"]
    if 200 <= status < 300:
        identifier = parsed.get(PROTOCOL["accepted"]["idField"]) if parsed else None
        if isinstance(identifier, str) and identifier:
            duplicate = parsed.get(PROTOCOL["accepted"]["duplicateField"]) is True
            return {"outcome": "accepted", "reportId": identifier, "duplicate": duplicate}
        return {"outcome": "notYet", "reason": "unrecognised"}
    if 300 <= status < 400:
        return {"outcome": "notYet", "reason": "redirect"}
    if status >= 500:
        return {"outcome": "notYet", "reason": "serverError"}
    if status in never_final:
        return {"outcome": "notYet", "reason": "notFound" if status == 404 else "rateLimited"}
    if 400 <= status < 500:
        reason = parsed.get(PROTOCOL["refusal"]["field"]) if parsed else None
        if isinstance(reason, str):
            return {"outcome": "refused", "status": status, "reason": reason}
        return {"outcome": "notYet", "reason": "unrecognised"}
    return {"outcome": "notYet", "reason": "unrecognised"}


def load_generated_models():
    spec = importlib.util.spec_from_file_location("audimus_models_generated", GENERATED_MODELS)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


class AbsentVectors(dict):
    def __missing__(self, key):
        return []


def read_vectors(name, directory=VECTORS):
    path = directory / name
    if directory != VECTORS and not path.exists():
        return AbsentVectors()
    return json.loads(path.read_text(encoding="utf-8"))


def check_vectors(directory=VECTORS):
    failures = []

    def vectors(name):
        return read_vectors(name, directory)

    def expect(label, actual, wanted):
        if actual != wanted:
            failures.append(f"{label}: expected {wanted!r}, got {actual!r}")

    models = load_generated_models()
    envelope = vectors("envelope.json")
    for case in envelope["reports"]:
        actual = canonical_json(models.Report.from_dict(case["input"]).to_dict())
        expect("envelope report " + case["name"], actual, case["canonical"])
    for case in envelope["attachments"]:
        actual = canonical_json(models.AttachmentUpload.from_dict(case["input"]).to_dict())
        expect("envelope attachment " + case["name"], actual, case["canonical"])
    for case in envelope["requests"]:
        headers = {
            PROTOCOL["headers"]["contentType"]: PROTOCOL["mediaTypes"]["json"],
            PROTOCOL["headers"]["idempotencyKey"]: case["key"],
        }
        expect("envelope request " + case["name"], headers, case["headers"])

    numbers = vectors("numbers.json")
    for case in numbers["cases"]:
        expect("number " + case["name"], canonical_json(case["input"]), case["canonical"])
    for name in numbers["rejected"]:
        try:
            canonical_json(rejected_number(name))
            failures.append(f"rejected number {name}: expected a ValueError, but it was written")
        except ValueError:
            pass

    for case in vectors("endpoint.json")["cases"]:
        expect("endpoint " + case["name"], endpoint_status(case["input"]), case["status"])

    for case in vectors("title.json")["cases"]:
        expect("title " + case["name"], title_from_note(case["note"]), case["title"])

    keys = vectors("keys.json")
    for key in keys["valid"]:
        expect("valid key " + key, bool(KEY_PATTERN.fullmatch(key)), True)
    for key in keys["invalid"]:
        expect("invalid key " + repr(key), bool(KEY_PATTERN.fullmatch(key)), False)
    for case in keys["derived"]:
        if "screenshot" in case:
            actual = screenshot_key(case["parent"], case["screenshot"])
        else:
            actual = diagnostics_key(case["parent"])
        expect("derived key " + case["name"], actual, case["key"])

    for case in vectors("issue.json")["cases"]:
        expect("issue title " + case["name"], title_from_note(case["public"]["note"]), case["title"])
        expect("issue body " + case["name"], issue_body(case["public"], case["ref"]), case["body"])

    for case in vectors("github_url.json")["cases"]:
        limit = case.get("maxUrlLength", PROTOCOL["github"]["maxUrlLength"])
        expect("github url " + case["name"], github_url(case["repo"], case["public"], limit), case["url"])

    for case in vectors("app_name.json")["cases"]:
        config = case["config"]
        expect("app name " + case["name"], app_name(config), case["appName"])
        expect("sheet title " + case["name"], sheet_title(config), case["sheetTitle"])
        expect("crash title " + case["name"], crash_title(config), case["crashTitle"])
        expect(
            "crash prefill " + case["name"],
            crash_prefill(config, case["errorType"]),
            case["crashPrefill"],
        )
        expect("support label " + case["name"], support_label(config), case["supportLabel"])
        expect("support hint " + case["name"], support_hint(config), case["supportHint"])

    for case in vectors("support_link.json")["cases"]:
        expect("support link " + case["name"], support_link(case["input"]), case["expect"])

    for case in vectors("emoji_split.json")["cases"]:
        expect("emoji split " + case["name"], split_leading_emoji(case["input"]), case["expect"])

    for case in vectors("classification.json")["cases"]:
        expect("classification " + case["name"], classify(case["status"], case["body"]), case["expect"])

    budget = vectors("budget.json")
    for case in budget["timeouts"]:
        expect(f"timeout for {case['bytes']} bytes", timeout_seconds(case["bytes"]), case["seconds"])
    for case in budget["backoff"]:
        expect(f"backoff after {case['attempts']} attempts", backoff_seconds(case["attempts"]), case["seconds"])

    return failures
