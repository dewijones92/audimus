# 14. Documentation generated from the contract

- Status: Accepted
- Date: 2026-12-08

## Context

The package is public, and pub.dev scores dartdoc coverage of its public API. The
public API of the Dart client is mostly generated: models, enums, protocol
constants and strings. The repository rule is that hand-written code carries no
comments. Written by hand in three other languages as well, descriptions would
drift from the contract just as copied constants do.

## Decision

- Every field, type and enumeration value in `contract/schema/report.v1.schema.json`
  has a `description`. Each enumeration also lists its values in
  `x-valueDescriptions`.
- Protocol and issue constants are described in sibling files,
  `contract/protocol/protocol.v1.docs.json` and `contract/issue/issue.v1.docs.json`,
  keyed by the same dotted paths the generator flattens them to. They are separate
  files because the protocol file is flattened into constants, so a description
  inside it would become a constant.
- The generator writes those descriptions as `///` comments in Dart, `/** */` in
  TypeScript and Kotlin, and docstrings and `#:` comments in Python. It also
  writes `docs/protocol.md`, a readable page of the endpoints, objects,
  enumerations and constants.
- `generate.py` fails if a description is missing, unknown, or not a single
  sentence ending with a full stop. `generate.py --check` covers the protocol
  page too.
- Report fields that reach the public issue carry `x-public: true`. The generator
  checks that the set matches the fields the issue vectors actually use, so the
  protocol page cannot misstate what becomes public.
- This is the one exception to the no-code-comments rule: comments written by the
  generator from the contract. Hand-written code stays free of comments.

## Consequences

- A contract change needs its description in the same edit, and the generator
  says what is missing.
- Descriptions are written once and reach every language and the protocol page.
- Descriptions of behaviour are claims. Each is checked against the client and the
  conformance kit when written, and one, the wording for the `held` receipt
  status, was inferred from client behaviour and needs a contract owner's eye.
- Generated Dart files carry `// dart format off` and are excluded from analysis,
  so the doc comments do not interact with `dart format` or `dart analyze`.
