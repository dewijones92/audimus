import argparse
import ast
import sys

import conformance
import docs
import emit_dart
import emit_docs
import emit_kotlin
import emit_python
import emit_ts
import model
import reference


def contract_problems():
    schema = model.load_model()
    protocol = model.load_json(model.PROTOCOL_PATH)
    issue = model.load_json(model.ISSUE_PATH)
    return docs.check_docs(schema, protocol, issue, docs.load_docs())


def outputs():
    schema = model.load_model()
    protocol = model.load_json(model.PROTOCOL_PATH)
    issue = model.load_json(model.ISSUE_PATH)
    wordings = model.load_wordings()
    contract_docs = docs.load_docs()
    return {
        "clients/dart/lib/src/generated/models.g.dart": emit_dart.emit_models(schema),
        "clients/dart/lib/src/generated/strings.g.dart": emit_dart.emit_strings(wordings),
        "clients/dart/lib/src/generated/protocol.g.dart": emit_dart.emit_protocol(protocol, issue, contract_docs),
        "clients/dart/lib/src/generated/version.g.dart": emit_dart.emit_version(model.dart_package_version()),
        "clients/ts/src/generated/models.generated.ts": emit_ts.emit_models(schema),
        "clients/ts/src/generated/strings.generated.ts": emit_ts.emit_strings(wordings),
        "clients/ts/src/generated/protocol.generated.ts": emit_ts.emit_protocol(protocol, issue, contract_docs),
        "clients/kotlin/src/main/kotlin/audimus/generated/Models.generated.kt": emit_kotlin.emit_models(schema),
        "clients/kotlin/src/main/kotlin/audimus/generated/Strings.generated.kt": emit_kotlin.emit_strings(wordings),
        "clients/kotlin/src/main/kotlin/audimus/generated/Protocol.generated.kt": emit_kotlin.emit_protocol(
            protocol, issue, contract_docs
        ),
        "server/app/generated/models_generated.py": emit_python.emit_models(schema),
        "server/app/generated/strings_generated.py": emit_python.emit_strings(wordings),
        "server/app/generated/protocol_generated.py": emit_python.emit_protocol(protocol, issue, contract_docs),
        "docs/protocol.md": emit_docs.emit_protocol_page(schema, protocol, issue, contract_docs),
    }


def main():
    parser = argparse.ArgumentParser(description="Generate types and wording from the contract.")
    parser.add_argument("--check", action="store_true", help="fail if the committed output differs")
    arguments = parser.parse_args()

    problems = contract_problems()
    if problems:
        for problem in problems:
            print(f"FAIL {problem}", file=sys.stderr)
        sys.exit(1)
    produced = outputs()
    for relative, content in produced.items():
        path = model.ROOT / relative
        if relative.endswith(".py"):
            try:
                ast.parse(content)
            except SyntaxError as error:
                problems.append(f"{relative}: generated Python does not parse: {error}")
        if arguments.check:
            current = path.read_text(encoding="utf-8") if path.exists() else None
            if current != content:
                problems.append(f"{relative}: differs from the contract (run python3 tools/gen/generate.py)")
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")
            print(f"wrote {relative}")

    if not problems:
        problems.extend(reference.check_vectors())
        problems.extend(conformance.check_conformance_files())
        problems.extend(conformance.check_must_fail_vectors())
        problems.extend(conformance.check_public_fields(model.load_model()))

    for problem in problems:
        print(f"FAIL {problem}", file=sys.stderr)
    if problems:
        sys.exit(1)
    print("generated output and conformance vectors are consistent" if arguments.check else "done")


if __name__ == "__main__":
    main()
