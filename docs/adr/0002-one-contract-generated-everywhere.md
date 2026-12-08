# 2. One contract, generated everywhere, with a drift gate

- Status: Accepted
- Date: 2026-12-04

## Context

The report shape, protocol numbers, wording and issue layout are needed by
clients in several languages and by a server. Copies drift, and a drifted copy is
a bug that only shows up on a real phone.

## Decision

- The contract in `contract/` is the only definition: the JSON Schema for the
  report, `protocol.v1.json` for headers, paths, key format, retry and timeout
  numbers and storage keys, `issue.v1.json` for the public issue, and
  `sheet.<code>.json` for wording.
- `tools/gen/generate.py` produces models, strings and protocol constants for
  Dart, TypeScript, Kotlin and Python using only the Python standard library.
- `generate.py --check` regenerates in memory and fails on any difference. CI runs
  it. A Python reference implementation in `tools/gen/reference.py` also checks
  that the conformance vectors still hold.
- This was proposed in the master plan, in answer to Dewi's request for the kit
  to be as DRY as possible.

## Consequences

- Editing a generated file by hand is wrong and CI catches it.
- A contract change always arrives with its regenerated output and vectors.
- The TypeScript and Kotlin output is generated, checked for drift, and
  type-checked in CI (`tsc` for TypeScript, `kotlinc` for Kotlin), but not run
  against the conformance vectors in this phase. There are no TypeScript or
  Kotlin clients yet.
- The generator also writes `docs/protocol.md` and the doc comments in the
  generated code from descriptions in the contract (see
  [ADR 14](0014-documentation-generated-from-the-contract.md)).
- Standard-library-only generation keeps the toolchain to Python 3.
