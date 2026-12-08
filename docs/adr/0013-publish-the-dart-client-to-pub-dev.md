# 13. Publishing the Dart client to pub.dev

- Status: Accepted
- Date: 2026-12-04 (updated 2026-12-08)

## Context

Apps that use the Dart client need a stable way to depend on it. A published
package gives them versions and a changelog, and pub.dev scores a package on its
readme, example, changelog, licence and documentation. The client lives in
`clients/dart/` in this repository, next to the contract it is generated from.

## Decision

- The package is published as `audimus`, the name already in
  `clients/dart/pubspec.yaml`.
- Versions are 0.x semantic versions. The first, 0.1.0, was published to pub.dev
  on 8 December 2026. While the major version is 0, any release may change the
  public API. 0.2.0 is such a release: it changes the public API and the storage
  layout, and its changelog lists every breaking change with how to migrate.
- Every report carries `clientVersion`, the package name and version
  (`audimus-dart/0.2.0`). It is generated into `lib/src/generated/version.g.dart`
  from `version` in `pubspec.yaml`, so the two cannot differ, and a test checks
  it.
- How a package version relates to the contract version is not yet decided. Today
  the contract has its own versions (the schema is `report.v1` and the protocol
  is `protocol.v1.json`, version 1), and nothing in this repository ties them to
  the package version.
- Versions are published by hand, after running `dart pub publish --dry-run`.
  CI runs the same dry run on every push, so a validation error shows up before a
  release is attempted. Publishing from CI on a tag is not set up, and its tag
  format is not decided.
- CI also scores the package with pana and fails below a minimum. The minimum is
  140 of the 160 points pana awards. That leaves room for one section to lose a
  few points, such as a dependency that has a newer major version, without
  failing a change, and it fails if documentation, analysis or conventions
  regress. The number is a first choice, to be tuned against the score of the
  first real run.
- CI analyses and tests the package on the oldest Dart SDK it supports, the one
  `sdk: ^3.7.0` in `clients/dart/pubspec.yaml` names, as well as on the Flutter
  stable it formats against. The minimum SDK job does not check formatting,
  because the formatter's style changes between SDK versions.
- The published archive leaves out `test/` (see `clients/dart/.pubignore`),
  because those tests read the contract from outside the package and cannot run
  from the archive. CI in this repository still runs them.
- A release is made in this order:
  1. Bump `version` in `clients/dart/pubspec.yaml`.
  2. Add a matching entry at the top of `clients/dart/CHANGELOG.md`.
  3. Run the checks listed in `CLAUDE.md`, then `dart pub publish --dry-run`.
  4. Tag the commit that was published.

## Consequences

- A pub.dev package name and a published version can never be deleted. A mistake
  in a release is corrected with a newer version, so the dry run and the
  checklist matter.
- The package is a public promise. Wording that overclaims, such as "never
  lost", stays on pub.dev for as long as that version exists.
- pub.dev scores dartdoc coverage of the public API. The doc comments in the
  generated Dart come from descriptions in the contract (see
  [ADR 14](0014-documentation-generated-from-the-contract.md)), so that score is
  not given up. The hand-written code stays free of comments.
- Until the version rule is decided, an app cannot tell from the package version
  alone which contract version it speaks.
- Moving to CI publishing later needs a workflow, a tag format, and publisher
  settings on pub.dev, and is a change to this record.
