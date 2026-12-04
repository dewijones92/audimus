# 13. Publishing the Dart client to pub.dev

- Status: Proposed
- Date: 2026-12-04

## Context

Apps that use the Dart client need a stable way to depend on it. A published
package gives them versions and a changelog, and pub.dev scores a package on its
readme, example, changelog and licence. The client lives in `clients/dart/` in
this repository, next to the contract it is generated from.

## Decision

- The package is published as `audimus`, the name already in
  `clients/dart/pubspec.yaml`.
- Versions are 0.x semantic versions. The first is 0.1.0. While the major
  version is 0, any release may change the public API.
- How a package version relates to the contract version is not yet decided. Today
  the contract has its own versions (the schema is `report.v1` and the protocol
  is `protocol.v1.json`, version 1), and nothing in this repository ties them to
  the package version.
- The owner publishes the first version by hand, after running
  `dart pub publish --dry-run`. Later versions are planned to be published by CI
  when a tag is pushed. That workflow does not exist yet, and its tag format is
  not yet decided.
- The published archive leaves out `test/` (see `clients/dart/.pubignore`),
  because those tests read the contract from outside the package and cannot run
  from the archive. CI in this repository still runs them.
- A release is made in this order:
  1. Bump `version` in `clients/dart/pubspec.yaml`.
  2. Add a matching entry at the top of `clients/dart/CHANGELOG.md`.
  3. Run the checks listed in `CLAUDE.md`, then `dart pub publish --dry-run`.
  4. Tag the commit that was published.
- Proposed in a review of the Dart client. The owner has not decided it.

## Consequences

- A pub.dev package name and a published version can never be deleted. A mistake
  in a release is corrected with a newer version, so the dry run and the
  checklist matter.
- The package is a public promise. Wording that overclaims, such as "never
  lost", stays on pub.dev for as long as that version exists.
- pub.dev also scores dartdoc coverage of the public API. The no-code-comments
  rule in `CLAUDE.md` gives that score up.
- Until the version rule is decided, an app cannot tell from the package version
  alone which contract version it speaks.
- Moving to CI publishing later needs a workflow, a tag format, and publisher
  settings on pub.dev, and is a change to this record.
