# 11. A conformance kit of vectors and scenarios

- Status: Accepted
- Date: 2026-12-04

## Context

Several clients must behave identically, including in the awkward cases. Prose
cannot prove that.

## Decision

- `contract/conformance/vectors/` holds single-function expectations: canonical
  JSON, titles, keys, issue text, the GitHub link, response classification and
  the timing numbers.
- `contract/conformance/scenarios/` holds whole histories in a small JSON
  language: submit, advance time, switch the network, script the server, drain,
  restart and expect. The README there documents it.
- Expected values come from the Python reference. `generate.py --check` proves
  the vectors still match it, and every client is to run the same files.
- Proposed in the master plan.

## Consequences

- Today CI runs every vector in both the Python reference and the Dart client,
  and every scenario in the Dart client only. The TypeScript and Kotlin output is
  generated and checked for drift, and will run the kit when those clients are
  built.
- The kit is itself tested: see
  [ADR 15](0015-conformance-files-are-validated-and-must-fail-cases-are-kept.md).
- A new client is finished when it passes the kit.
- A behaviour change starts with a vector or a scenario, then the reference,
  then the clients.
