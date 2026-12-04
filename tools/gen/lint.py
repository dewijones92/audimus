import os
import re
import sys
from pathlib import Path

from model import PLACEHOLDER, ROOT, load_json, placeholders_of, wording_files

BASE_CODE = "en"

SYMBOL_RANGES = (
    (0x2190, 0x21FF),
    (0x2300, 0x23FF),
    (0x2460, 0x24FF),
    (0x25A0, 0x25FF),
    (0x2600, 0x27BF),
    (0x2900, 0x297F),
    (0x2B00, 0x2BFF),
)

DEFAULT_EMOJI_BMP = (
    (0x231A, 0x231B),
    (0x23E9, 0x23EC),
    (0x23F0, 0x23F0),
    (0x23F3, 0x23F3),
    (0x25FD, 0x25FE),
    (0x2614, 0x2615),
    (0x2648, 0x2653),
    (0x267F, 0x267F),
    (0x2693, 0x2693),
    (0x26A1, 0x26A1),
    (0x26AA, 0x26AB),
    (0x26BD, 0x26BE),
    (0x26C4, 0x26C5),
    (0x26CE, 0x26CE),
    (0x26D4, 0x26D4),
    (0x26EA, 0x26EA),
    (0x26F2, 0x26F3),
    (0x26F5, 0x26F5),
    (0x26FA, 0x26FA),
    (0x26FD, 0x26FD),
    (0x2705, 0x2705),
    (0x270A, 0x270B),
    (0x2728, 0x2728),
    (0x274C, 0x274C),
    (0x274E, 0x274E),
    (0x2753, 0x2755),
    (0x2757, 0x2757),
    (0x2795, 0x2797),
    (0x27B0, 0x27B0),
    (0x27BF, 0x27BF),
    (0x2B1B, 0x2B1C),
    (0x2B50, 0x2B50),
    (0x2B55, 0x2B55),
)

VARIATION_SELECTOR = 0xFE0F
ZERO_WIDTH_JOINER = 0x200D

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
}

REQUIRED_PHRASES = {
    ("strings", "sheet", "publicNotice"): ("public issue",),
    ("strings", "sheet", "githubLink"): ("Post with my own GitHub account",),
    ("strings", "sheet", "keepOnPi"): ("Keep this one on my Pi",),
    ("strings", "receipt", "checking"): ("Having a quick check first",),
    ("strings", "askOnce", "question"): ("Send crash reports automatically",),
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


def is_emoji_code_point(code_point, next_code_point):
    if code_point >= 0x1F000:
        return True
    if any(low <= code_point <= high for low, high in DEFAULT_EMOJI_BMP):
        return True
    in_symbols = any(low <= code_point <= high for low, high in SYMBOL_RANGES)
    return in_symbols and next_code_point == VARIATION_SELECTOR


def starts_with_emoji(text):
    code_points = [ord(char) for char in text]
    if not code_points:
        return False
    following = code_points[1] if len(code_points) > 1 else None
    return is_emoji_code_point(code_points[0], following)


def contains_emoji(text):
    code_points = [ord(char) for char in text]
    for index, code_point in enumerate(code_points):
        if code_point in (VARIATION_SELECTOR, ZERO_WIDTH_JOINER):
            return True
        following = code_points[index + 1] if index + 1 < len(code_points) else None
        if is_emoji_code_point(code_point, following):
            return True
    return False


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
            if group == "strings" and not starts_with_emoji(template):
                problems.append(f"{where}: must start with an emoji")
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


def lint_forbidden_terms():
    raw = os.environ.get("AUDIMUS_FORBIDDEN_TERMS", "").strip()
    if not raw:
        print("forbidden-terms scan skipped: AUDIMUS_FORBIDDEN_TERMS is not set")
        return []
    patterns = [re.compile(term.strip(), re.IGNORECASE) for term in raw.split(",") if term.strip()]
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
