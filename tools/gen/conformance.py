import json
import re

import jsonschema_lite
import reference
from model import ROOT

CONFORMANCE = ROOT / "contract" / "conformance"
SCENARIO_SCHEMA = CONFORMANCE / "scenario.schema.json"
SCENARIOS = CONFORMANCE / "scenarios"
MUST_FAIL = CONFORMANCE / "must-fail"
MUST_FAIL_SCENARIOS = MUST_FAIL / "scenarios"
MUST_FAIL_MALFORMED = MUST_FAIL / "malformed"
MUST_FAIL_VECTORS = MUST_FAIL / "vectors"

VECTOR_LABELS = {
    "title.json": "title",
    "classification.json": "classification",
    "support_link.json": "support link",
}


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def relative(path):
    return path.relative_to(ROOT).as_posix()


def scenario_errors(path, schema):
    try:
        return jsonschema_lite.validate(read(path), schema)
    except ValueError as error:
        return [str(error)]


def check_conformance_files():
    problems = []
    schema = read(SCENARIO_SCHEMA)
    names = {}

    for directory, should_be_valid in (
        (SCENARIOS, True),
        (MUST_FAIL_SCENARIOS, True),
        (MUST_FAIL_MALFORMED, False),
    ):
        files = sorted(directory.glob("*.json"))
        if not files:
            problems.append(f"{relative(directory)}: no scenario files found")
        for path in files:
            errors = scenario_errors(path, schema)
            if should_be_valid:
                for error in errors:
                    problems.append(f"{relative(path)}: {error}")
                name = read(path).get("name")
                if name in names:
                    problems.append(f"{relative(path)}: the name {name!r} is also used by {names[name]}")
                names[name] = relative(path)
            elif not errors:
                problems.append(f"{relative(path)}: is meant to be malformed but the scenario schema accepts it")
    return problems


def check_must_fail_vectors():
    problems = []
    files = sorted(MUST_FAIL_VECTORS.glob("*.json"))
    if not files:
        return [f"{relative(MUST_FAIL_VECTORS)}: no vector files found"]
    failures = reference.check_vectors(MUST_FAIL_VECTORS)
    for path in files:
        label = VECTOR_LABELS.get(path.name)
        if label is None:
            problems.append(f"{relative(path)}: add it to VECTOR_LABELS in tools/gen/conformance.py")
            continue
        cases = read(path)["cases"]
        if not cases:
            problems.append(f"{relative(path)}: has no cases")
        for case in cases:
            prefix = f"{label} {case['name']}:"
            if not any(failure.startswith(prefix) for failure in failures):
                problems.append(f"{relative(path)}: {case['name']!r} is meant to fail but the reference accepted it")
    return problems


def check_public_fields(model):
    report = next(cls for cls in model.classes if cls.name == "Report")
    declared = {field.name for field in report.fields if field.public}
    used = set()
    for case in reference.read_vectors("issue.json")["cases"]:
        used.update(case["public"])
    problems = []
    if declared != used:
        problems.append(
            "report schema x-public fields "
            f"{sorted(declared)} differ from the fields the issue vectors use {sorted(used)}"
        )
    problems.extend(check_dart_public_report(declared))
    return problems


def check_dart_public_report(declared):
    source = (ROOT / "clients" / "dart" / "lib" / "src" / "issue_text.dart").read_text(encoding="utf-8")
    start = source.index("final class PublicReport {")
    end = source.index("\n}\n", start)
    held = set(re.findall(r"^\s+final\s+[\w<>?]+\s+(\w+);", source[start:end], re.MULTILINE))
    problems = []
    if held != declared:
        problems.append(
            f"the hand-written PublicReport in issue_text.dart holds {sorted(held)}, "
            f"but the schema's x-public fields are {sorted(declared)}"
        )
    read = set(re.findall(r"\breport\.(\w+)", source))
    stray = read - declared - {"withNote"}
    if stray:
        problems.append(f"issue_text.dart reads {sorted(stray)} from a public report, and they are not x-public fields")
    return problems
