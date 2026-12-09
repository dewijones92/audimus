# Architecture decision records

One file per decision: `NNNN-short-title.md` with status, date, context,
decision and consequences. Create, update or supersede the relevant ADR in the
same change as the code (see `CLAUDE.md`).

| # | Decision | Status |
|---|---|---|
| 1 | [A public, app-agnostic kit under Apache-2.0](0001-public-app-agnostic-kit-under-apache-2.md) | Accepted |
| 2 | [One contract, generated everywhere, with a drift gate](0002-one-contract-generated-everywhere.md) | Accepted |
| 3 | [Headless clients with injected storage and transport](0003-headless-clients-with-injected-storage-and-transport.md) | Accepted |
| 4 | [The outbox: disk first, delete on a confirmed receipt, no attempt cap](0004-outbox-disk-first-newest-first-no-attempt-cap.md) | Accepted |
| 5 | [Only a JSON refusal from our own server is final](0005-only-a-json-refusal-is-final.md) | Accepted |
| 6 | [Every note is public, with a keep-private option on trusted devices](0006-every-note-is-public-with-an-optional-private-route.md) | Accepted |
| 7 | [Crash reports are sent automatically only after an ask-once choice](0007-crash-reports-are-sent-only-after-an-ask-once-choice.md) | Accepted |
| 8 | ["Post with my own GitHub account" and the issue template](0008-post-with-my-own-github-account-and-the-issue-template.md) | Accepted |
| 9 | [Tick boxes and the item chip](0009-tick-boxes-and-the-item-chip.md) | Accepted |
| 10 | [Wording rules: emoji first, plain tips, UK spelling](0010-wording-rules.md) | Accepted |
| 11 | [A conformance kit of vectors and scenarios](0011-conformance-vectors-and-scenarios.md) | Accepted |
| 12 | [One support link rule and one set of wording](0012-one-support-link-rule-and-wording.md) | Accepted |
| 13 | [Publishing the Dart client to pub.dev](0013-publish-the-dart-client-to-pub-dev.md) | Accepted |
| 14 | [Documentation generated from the contract](0014-documentation-generated-from-the-contract.md) | Accepted |
| 15 | [Conformance files are validated and must-fail cases are kept](0015-conformance-files-are-validated-and-must-fail-cases-are-kept.md) | Accepted |
| 16 | [A dev server for trying a client by hand](0016-a-dev-server-for-trying-a-client-by-hand.md) | Accepted |
| 17 | [Storage layout 2, and the one-time move from layout 1](0017-storage-layout-2-and-its-migration.md) | Accepted |
| 18 | [Canonical JSON writes numbers one way in every client](0018-canonical-json-numbers.md) | Accepted |
| 19 | [Receipts: one batch status request, and a closed state](0019-batch-status-and-the-closed-state.md) | Accepted |
| 20 | [The endpoint rule, and what a client does with no usable endpoint](0020-the-endpoint-rule-and-not-configured.md) | Accepted |
| 21 | [Attachments have byte limits, applied when they are saved](0021-attachment-byte-limits.md) | Accepted |
| 22 | [Withdrawing a waiting note, and keeping a refused one](0022-withdrawing-a-note-and-keeping-a-refused-one.md) | Accepted |
| 23 | [A Flutter companion package built on the Dart client](0023-a-flutter-companion-package-built-on-the-dart-client.md) | Proposed |
