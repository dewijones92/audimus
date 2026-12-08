# 15. Conformance files are validated and must-fail cases are kept

- Status: Accepted
- Date: 2026-12-08

## Context

A conformance kit that accepts anything proves nothing. Two weaknesses were
found: the Dart scenario runner ignored a misspelt `expect` key, so a typo turned
an assertion into nothing and the scenario passed; and nothing showed that the
runner and the vectors can fail at all.

## Decision

- `contract/conformance/scenario.schema.json` describes every scenario file. It
  sets `additionalProperties: false` throughout, so an unknown key is an error.
  `generate.py --check` validates every scenario against it with a small
  standard-library validator in `tools/gen/jsonschema_lite.py`, which raises on
  any schema keyword it does not support rather than skipping it.
- The Dart scenario runner reads its allowed keys from the same schema file, so
  the list is not copied into Dart, and it fails on an unknown key or op.
- `contract/conformance/must-fail/` holds cases that must be rejected:
  - `scenarios/` are valid in shape but make a false claim, and the runner must
    fail them;
  - `malformed/` are invalid against the schema, so the Python validation must
    reject each one. The Dart runner must fail each one too, but it does not
    validate against the schema: it fails an unknown key or op by its own check,
    and `an-unknown-receipt-state` because no receipt is in that state, so its
    `receipts` expectation does not match;
  - `vectors/` are deliberately wrong expectations, and the Python reference must
    reject each case.
  The Dart tests assert that each must-fail case fails.
- CI type-checks the generated TypeScript with a pinned `tsc` and compiles the
  generated Kotlin with a pinned `kotlinc`.

## Consequences

- A typo in a scenario fails the check instead of passing quietly.
- A runner that stops failing is noticed, because the must-fail cases then pass.
- Adding a scenario key is a schema change, so the Python validator, the Dart
  runner and the documentation move together.
- The type-checks prove that the generated TypeScript and Kotlin compile, and
  nothing more. They do not run the conformance kit.
