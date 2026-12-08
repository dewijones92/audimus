import os
import re
import sys
from pathlib import Path

from emoji import contains_emoji, split_leading_emoji
from model import PLACEHOLDER, ROOT, load_json, placeholders_of, wording_files

BASE_CODE = "en"
REQUIRE_TERMS_VARIABLE = "AUDIMUS_REQUIRE_FORBIDDEN_TERMS"

US_SPELLING = re.compile(
    r"\b(color\w*|favorite\w*|behavior\w*|organiz\w*|analyz\w*|"
    r"customiz\w*|realiz\w*|recogniz\w*|apologiz\w*|optimiz\w*|summariz\w*|prioritiz\w*|"
    r"center\w*|canceled|canceling|honor\w*|neighbor\w*|catalog\w*|gray|labeled|traveled|"
    r"modeling|defense|license[sd]?)\b",
    re.IGNORECASE,
)

REQUIRED_PLACEHOLDERS = {
    ("strings", "sheet", "title"): {"app"},
    ("strings", "sheet", "itemChip"): {"item"},
    ("strings", "sheet", "noteTooLong"): {"max"},
    ("strings", "crash", "title"): {"app"},
    ("strings", "crash", "prefill"): {"app", "errorType"},
    ("strings", "outbox", "waiting"): {"count"},
    ("strings", "outbox", "waitingLong"): {"count"},
    ("strings", "receipt", "shipped"): {"version"},
    ("tips", "sheet", "removeItem"): {"item"},
    ("strings", "support", "label"): {"app"},
    ("tips", "support", "opensInBrowser"): {"app"},
}

REQUIRED_PHRASES = {
    ("strings", "sheet", "publicNotice"): ("public issue",),
    ("strings", "sheet", "githubLink"): ("Post with my own GitHub account",),
    ("strings", "sheet", "keepPrivate"): ("Keep this one private",),
    ("strings", "receipt", "checking"): ("Having a quick check first",),
    ("strings", "askOnce", "question"): ("Send crash reports automatically",),
    ("strings", "support", "label"): ("Support",),
    ("tips", "support", "opensInBrowser"): ("in your browser",),
}

TEXT_SUFFIXES = {
    ".md",
    ".json",
    ".py",
    ".dart",
    ".ts",
    ".kt",
    ".yml",
    ".yaml",
    ".txt",
    ".toml",
    ".gitignore",
    "",
}

SKIPPED_DIRS = {".git", ".dart_tool", "node_modules", "__pycache__", "build"}


def leaves(node, prefix=()):
    for key, value in node.items():
        path = prefix + (key,)
        if isinstance(value, dict):
            yield from leaves(value, path)
        else:
            yield path, value


def load_leaves(path):
    raw = load_json(path)
    return raw, {key_path: value for key_path, value in leaves({"strings": raw["strings"], "tips": raw["tips"]})}


def dotted(key_path):
    return ".".join(key_path)


def lint_wording():
    problems = []
    files = wording_files()
    by_code = {path.name.split(".")[1]: path for path in files}
    if BASE_CODE not in by_code:
        return [f"contract/strings/sheet.{BASE_CODE}.json is required"]

    base_raw, base_leaves = load_leaves(by_code[BASE_CODE])
    declared = set(base_raw.get("placeholders", {}))

    for code, path in sorted(by_code.items()):
        raw, found = load_leaves(path)
        label = f"sheet.{code}.json"
        if set(found) != set(base_leaves):
            missing = sorted(dotted(key) for key in set(base_leaves) - set(found))
            extra = sorted(dotted(key) for key in set(found) - set(base_leaves))
            problems.append(f"{label}: keys differ from {BASE_CODE} (missing {missing}, extra {extra})")
            continue

        for key_path, template in found.items():
            where = f"{label} {dotted(key_path)}"
            if not isinstance(template, str) or not template.strip():
                problems.append(f"{where}: must be a non-empty string")
                continue
            if template != template.strip():
                problems.append(f"{where}: has leading or trailing space")
            if "  " in template:
                problems.append(f"{where}: has a double space")

            group = key_path[0]
            if group == "strings":
                parts = split_leading_emoji(template)
                if not parts["emoji"] or not parts["text"]:
                    problems.append(f"{where}: must be an emoji, one space, then text")
            if group == "tips" and contains_emoji(template):
                problems.append(f"{where}: tips are plain text and must not contain an emoji")

            leftover = PLACEHOLDER.sub("", template)
            if "{" in leftover or "}" in leftover:
                problems.append(f"{where}: has a stray brace")

            used = set(placeholders_of(template))
            unknown = used - declared
            if unknown:
                problems.append(f"{where}: undeclared placeholders {sorted(unknown)}")
            if used != set(placeholders_of(base_leaves[key_path])):
                problems.append(f"{where}: placeholders differ from {BASE_CODE}")

            if code == BASE_CODE or raw.get("locale", "").lower() == "en-gb":
                match = US_SPELLING.search(PLACEHOLDER.sub("", template))
                if match:
                    problems.append(f"{where}: UK spelling expected, found {match.group(0)!r}")

        for key_path, expected in REQUIRED_PLACEHOLDERS.items():
            if key_path in found and set(placeholders_of(found[key_path])) != expected:
                problems.append(f"{label} {dotted(key_path)}: must use exactly {sorted(expected)}")

        if code == BASE_CODE:
            for key_path, phrases in REQUIRED_PHRASES.items():
                text = found.get(key_path, "")
                for phrase in phrases:
                    if phrase not in text:
                        problems.append(f"{label} {dotted(key_path)}: must contain {phrase!r}")

    return problems


def report_skipped_scan():
    message = (
        "The forbidden-terms scan did NOT run: AUDIMUS_FORBIDDEN_TERMS holds no terms. "
        "No file was checked for app or host names. "
        "This is expected on a pull request from a fork, where secrets are withheld; "
        "a maintainer must run the scan before merging."
    )
    banner = "!" * 78
    print(f"{banner}\n{message}\n{banner}", file=sys.stderr)
    if os.environ.get("GITHUB_ACTIONS") == "true":
        print(f"::warning title=Forbidden-terms scan skipped::{message}")
        summary = os.environ.get("GITHUB_STEP_SUMMARY")
        if summary:
            with open(summary, "a", encoding="utf-8") as handle:
                handle.write(f"### Forbidden-terms scan skipped\n\n{message}\n")
    if os.environ.get(REQUIRE_TERMS_VARIABLE, "").strip().lower() in {"1", "true", "yes"}:
        return [f"{REQUIRE_TERMS_VARIABLE} is set, so an AUDIMUS_FORBIDDEN_TERMS with no terms is a failure"]
    return []


def lint_forbidden_terms():
    raw = os.environ.get("AUDIMUS_FORBIDDEN_TERMS", "")
    terms = [term.strip() for term in raw.split(",") if term.strip()]
    if not terms:
        return report_skipped_scan()
    patterns = [re.compile(term, re.IGNORECASE) for term in terms]
    problems = []
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file() or any(part in SKIPPED_DIRS for part in path.relative_to(ROOT).parts):
            continue
        if path.suffix not in TEXT_SUFFIXES:
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        for number, line in enumerate(text.splitlines(), start=1):
            for pattern in patterns:
                if pattern.search(line):
                    problems.append(f"{path.relative_to(ROOT)}:{number}: names an app (pattern index {patterns.index(pattern)})")
    return problems


def main():
    problems = lint_wording() + lint_forbidden_terms()
    if problems:
        for problem in problems:
            print(problem, file=sys.stderr)
        print(f"{len(problems)} problem(s)", file=sys.stderr)
        return 1
    print("wording lint passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
