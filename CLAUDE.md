# Audimus

A shared, app-agnostic kit for in-app feedback and error reporting: one contract,
a generator that turns it into code for several languages, a headless Dart
client, and a conformance kit of shared vectors and scenarios. CI runs the Dart
client against the kit, and the Python reference checks every vector (the
`contract` job runs `generate.py --check`, which runs `reference.check_vectors`).
The TypeScript and Kotlin output is generated, drift-checked and type-checked
(`tsc`, `kotlinc`) only, and will run the kit when those clients are built.

See also: [README.md](./README.md) · [docs/adr/](./docs/adr/README.md) ·
[contract/conformance/README.md](./contract/conformance/README.md).
Keep this file to principles and non-obvious facts; the code is the source of
truth for detail.

## Rules that matter most

- **This repository names no apps.** Not in code, docs, tests, fixtures,
  commit messages or examples. Use `example-app` and `example-org`. Which app
  reports to which repository is configuration that lives elsewhere. The lint
  (`tools/gen/lint.py`) fails on any term listed in `AUDIMUS_FORBIDDEN_TERMS`
  (comma separated, a CI secret, never committed). Run it with that variable set
  before committing docs.
- **No hand-written code comments.** Names carry the meaning. The exceptions are
  the `// dart format off` header and the doc comments the generator writes from
  the contract's descriptions ([ADR 14](docs/adr/0014-documentation-generated-from-the-contract.md)).
  The why of a decision goes in an ADR or the commit message.
- **UK English** in wording, docs and commit messages. No emojis in code, docs
  or commits. Emojis belong only in the wording leaves of
  `contract/strings/*.json`.
- **Decision attribution is exact.** Write "decided by Dewi" only where a task
  file or his own message says so. Otherwise write "proposed in the master
  plan" or "proposed in Phase A".

## One source of truth

The contract in `contract/` is the only place a constant, a format or a piece of
wording is defined. Every `generated` directory under `clients/` and `server/`
is output: never edit them by hand.

- Change the contract, then run `python3 tools/gen/generate.py`, and commit the
  contract and the regenerated output together. `docs/protocol.md` is generated
  too: never edit it by hand.
- Every schema field, type and enum value needs a `description`, and every
  protocol and issue constant needs an entry in its `*.docs.json` file. The
  generator fails on a missing or unknown one, and writes them into the doc
  comments of every language and into `docs/protocol.md`.
- `python3 tools/gen/generate.py --check` fails on any drift. CI runs it.
- The Python reference implementation in `tools/gen/reference.py` produces the
  expected values in `contract/conformance/vectors/`. Vectors are authored with
  `tools/gen/author_vectors.py`; `--check` proves they still match the
  reference. Every client must reproduce them exactly.
- Before writing logic in a client, check whether the contract or an existing
  helper already owns it.

## Contract layout

- `contract/schema/report.v1.schema.json`: the report envelope. Within a version
  the schema only grows; a breaking change is a new version. `x-public` marks
  the fields that reach the public issue, and `x-valueDescriptions` describes
  each enum value.
- `contract/protocol/protocol.v1.json`: headers, paths, key format, retry and
  timeout numbers, storage keys, limits. Its descriptions are in
  `protocol.v1.docs.json`, and the issue's in `contract/issue/issue.v1.docs.json`.
- `contract/strings/sheet.<code>.json`: wording. `strings` leaves start with an
  emoji; `tips` are plain text. Placeholders are declared once and every
  translation must use the same set.
- `contract/issue/issue.v1.json`: the title and body templates for the public
  issue.
- `contract/conformance/`: vectors (single-function expectations), scenarios
  (whole send histories), `scenario.schema.json` (unknown keys are errors) and
  `must-fail/` (cases a runner must reject). The README there describes the
  scenario language.
- `tools/dev_server/dev_server.py`: a standard-library server for trying a client
  by hand ([ADR 16](docs/adr/0016-a-dev-server-for-trying-a-client-by-hand.md)).

## Behaviour that is easy to get wrong

- **Disk first.** A note is written to the store before any request. It is
  deleted only after a 2xx whose JSON body has a non-empty string `id`, after a
  final JSON refusal (next point), or, for an attachment, when its note was
  refused. Any other 2xx (a sign-in page, a proxy "OK") means not yet.
- **Only our server can say no for good.** A 4xx is final only when the body is
  JSON with a string `refused` field, and the status is not 404, 408, 425 or
  429. A bare 413 from a proxy is kept and retried.
- **No attempt cap.** A note is kept for as long as it takes. Backoff grows but
  never gives up.
- **Offline is not a failure.** An offline try is counted separately, sets no
  backoff and ends the pass at once. Two consecutive other failures end a pass
  too.
- **Order.** Notes before attachments. Within each, an entry not waiting out a
  backoff goes first, then newest first, ties broken by key in code point order,
  so an entry that can never succeed cannot starve older ones (ADR 4). An
  attachment waits until its note has left the outbox. A refused note drops its
  attachments and its receipt keeps the words and the reason (ADR 22).
- **Never private data on the wire in clear text.** The endpoint must be `https`,
  or `http` to `localhost` or `127.0.0.1`. Otherwise nothing is sent and the
  notes wait (ADR 20).
- **Never public.** An automatic report, a report of kind `crash` and a report
  with `keepPrivate` true are never posted publicly, and the client marks every
  automatic report `keepPrivate` (ADR 6). A report queued under `always` is not
  sent after the person says `never` (ADR 7).
- **Storage is layout 2** (ADR 17): metadata and body per entry, one key per
  receipt, `audimus.layout` written last, and a one-time migration from layout 1.
  Change a key name in the contract and the migration together.
- **Canonical JSON** is hand-written in each client (sorted keys by code point,
  lower-case `\u00xx` escapes, raw non-ASCII, numbers written as JavaScript
  writes them) because standard encoders differ. The envelope and number vectors
  pin it (ADR 18).
- **The public issue never carries private data.** The GitHub link and the issue
  body are built from the note, the app name, version, platform and optional
  item only. Never the email, diagnostics or screenshots. The pre-filled link is
  cut to `maxUrlLength` by trimming the note.
- **Long values are cut, not refused.** The exception, the stack trace, the
  item's kind, id and title, and the version, build, OS, install and client
  fields are cut to their schema limits in code points before a report is saved,
  so one long lesson sentence cannot get a whole report refused and silently
  dropped. An attachment over its byte limit is left out and reported in
  `SubmitResult.skipped` (ADR 21).
- **Server-side checks are the real guard.** `keepPrivate` and
  `trustedDevice` on the client are interface hints; whether a note may be kept
  off GitHub is decided by the server.

## Clients

- Clients are headless. Storage (`AudimusStore`) and transport (`SendFunction`)
  are injected, so the core has no `dart:io` and no platform code. Optional gzip
  is injected too.
- `AudimusConfig.app` is the machine id and is what reports and the public
  issue's facts line carry. `displayName` is optional, and `appName` (the
  display name, else `app`) is what any human-facing string with an `{app}`
  placeholder must use.
- A failed on-device save of a note throws `SaveFailedException`, whose
  `message` is the shared `sheet.saveFailed` wording, so apps show it rather than
  writing their own, and it is the only exception `submit` throws for a value
  that cannot be written. A failed attachment save is logged and listed in
  `SubmitResult.skipped`; a failed automatic crash save returns null.
- Gzip may finish later (`FutureOr`), and a failing encoder means the request
  goes out uncompressed.
- `splitLeadingEmoji` splits a wording string into its leading emoji and the
  rest, so UI that shows the emoji as a badge takes it from the contract string
  instead of retyping it. The rule lives in `tools/gen/emoji.py` (reference) and
  `clients/dart/lib/src/emoji.dart`, both reading the emoji tables in
  `protocol.v1.json`, and is pinned by `vectors/emoji_split.json`. The TypeScript
  and Kotlin clients are not built yet: when they are, each must add the same
  helper (hand-written, using the generated emoji constants) and pass those
  vectors. The wording lint enforces "emoji, one space, text" on every `strings`
  leaf.
- **Support links** are a build-time value each app owns; the kit owns only the
  rule and the wording ([ADR 12](docs/adr/0012-one-support-link-rule-and-wording.md)).
  A value is usable only if, once trimmed, it is `https://` (any case), a host
  of letters, digits, dots and hyphens, an optional port, then an optional path,
  query or fragment with no whitespace or control character. Anything else,
  empty included, means no button, and there is no fallback link. The rule is
  `supportLink` in `protocol.v1.json`, implemented in `reference.py`
  (`support_link`) and `usableSupportUrl` in `clients/dart`, and pinned by
  `vectors/support_link.json`. The wording is `strings.support.label` and
  `tips.support.opensInBrowser`, both taking `{app}`. The same rule gates
  `Receipt.issueUrl`, on read from storage and on a status reply; an unusable
  link is dropped. The TypeScript and Kotlin clients are not built yet: each
  must add the same helper, apply it to receipt issue links and pass those
  vectors.
- `SheetState` is immutable. The screenshot tick always starts off. The
  diagnostics tick starts from the remembered choice.
- A new client language needs: generated types, strings and constants; the
  vectors; the scenario runner; and the same behaviour list above.

## Checks before committing

```sh
python3 tools/gen/generate.py --check
python3 tools/gen/lint.py
cd clients/dart && dart format --output=none --set-exit-if-changed . && dart analyze --fatal-infos && dart test
cd clients/dart && dart run example/main.dart < /dev/null
cd clients/dart_flutter && dart format --output=none --set-exit-if-changed . && flutter analyze --fatal-infos && flutter test
```

`clients/dart_flutter` is the Flutter companion (`audimus_flutter`, ADR 23). Its
library exports a fixed list of names, so a new public name needs adding to
`lib/audimus_flutter.dart` and to the README table. It depends on the published
`audimus`, so to try it against kit changes that are not released, put a
`pubspec_overrides.yaml` with a path override to `../dart` next to its
`pubspec.yaml`. That file is gitignored and left out of the published archive.

CI runs the same, and also `dart pub publish --dry-run`, a pana score check
(`tools/ci/pana_score.py`), the Dart tests on the minimum SDK, `tsc` over
`clients/ts` and `kotlinc` over `clients/kotlin`. The `dart-flutter` job checks
the format of, analyses and tests `clients/dart_flutter` (the web store in Chrome
as well), analyses its example and runs `flutter pub publish --dry-run`. Format is `dart format` at its
default 80 columns; keep reformatting out of feature commits. Set
`AUDIMUS_FORBIDDEN_TERMS` when running the lint: with it empty the scan is
skipped and the lint says so loudly, and with `AUDIMUS_REQUIRE_FORBIDDEN_TERMS`
set to `true` an empty list is a failure (CI sets it for every change that is not
from a fork).

## Decisions

Architecture decisions live in `docs/adr/NNNN-short-title.md` (status, date,
context, decision, consequences). Add one when a change makes a decision; update
or supersede one when a change alters it. A stale ADR is worse than none.
