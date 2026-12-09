# Audimus

Audimus is a small, friendly kit for listening to the people who use your app.

It gives an app a way to say "tell us what you think" and a way to hear about
crashes, without building the plumbing from scratch each time. A person writes a
note, optionally attaches a screenshot or a few diagnostics, and taps send. The
note turns into a public GitHub issue, so everyone can see it, add ideas and
follow along. Anything private (an email address, diagnostics, a screenshot)
stays private.

The name is Latin for "we hear" or "let it be heard". That is the whole idea.

## Why a shared kit

Collecting feedback sounds easy until you meet real phones. Signal drops
halfway through a send. A reply gets lost after the server has already saved the
note. A proxy answers with a page that says "OK" and nothing has been stored.
Audimus puts the careful answers to all of that in one place, so each app gets
them for free and every fix reaches every app.

The pieces:

- **A contract** in `contract/`: the report schema, the protocol constants, the
  wording shown to people, the GitHub issue layout, and a conformance kit of
  shared test vectors and scenarios. Everything else is built from it.
- **A generator** in `tools/gen/`: turns the contract into types, strings and
  constants for Dart, TypeScript, Kotlin and Python, with doc comments taken
  from the contract, writes the protocol page in `docs/`, and fails the build if
  the generated code ever drifts from the contract.
- **A Dart client** in `clients/dart/`: pure Dart, no platform code. It writes
  notes to disk first and keeps each one until the server accepts it or refuses
  it for good.
- **A Flutter companion** in `clients/dart_flutter/`: the feedback sheet and
  button, a settings row, screenshots, crash capture with an ask-once choice, a
  file store and a web store, and the background sending, all built on the Dart
  client. An app adds it in a few lines and keeps its own look through builders.

Your app brings its own storage and its own way of making a web request, and
passes both in. That keeps the client easy to test and easy to use anywhere
Dart runs.

## How a note travels

1. The person writes a note and taps send. The note is written to the device
   before anything else happens.
2. The client tries to send it. If there is no signal, nothing is lost and
   nothing is retried in a tight loop. The note simply waits.
3. When the server confirms it has the note, and says which report it is, the
   saved copy is removed. Not before.
4. If the server says the note cannot be accepted, and says so clearly in the
   documented way, the client stops sending it and tells the person. The note's
   words and the reason stay on the device, so nothing the person wrote is lost.
5. Screenshots and diagnostics follow their note, never ahead of it. One that is
   too big for the server is left out, and the app is told.
6. While a note is still waiting, the person can take it back.

The person can always see what is still waiting, and what has become of what
they sent: still being checked, public, shipped, or closed.

## Principles

- **Public by default, private where it matters.** The note is a public issue.
  Emails, diagnostics and screenshots are never put in it, and a crash report,
  an automatic report or anything asked to be kept private is never posted.
- **Nothing leaves in clear text.** The endpoint must be `https`, with plain
  `http` allowed only to `localhost` and `127.0.0.1` for development.
- **Honest wording.** What the screen says is what happens.
- **Keep every note until the server answers.** Disk first. A note is deleted
  only when the server accepts it or refuses it for good, and a refused note
  shows as refused among the person's newest 200 receipts.
- **One source of truth.** The contract is written once and generated
  everywhere. Hand-edited copies are a bug.
- **Kind to the person using it.** Plain words, friendly tone, UK spelling.

## Working on it

You need Python 3 and the Dart SDK, and the Flutter SDK for `clients/dart_flutter`.

```sh
python3 tools/gen/generate.py            # regenerate from the contract
python3 tools/gen/generate.py --check    # fail if anything has drifted
python3 tools/gen/lint.py                # wording and repository lint

cd clients/dart
dart pub get
dart test

cd ../dart_flutter
flutter pub get
flutter test
```

The shared test vectors and scenarios in `contract/conformance/` are how a client
proves it behaves the same way. They are plain JSON, so a client in any language
can run them. Today CI runs every vector against the Python reference as well as
the Dart client (the `contract` job runs `generate.py --check`, which runs
`reference.check_vectors`), and every scenario against the Dart client. The
TypeScript and Kotlin output is generated, checked for drift and type-checked,
and will run them when those clients are built. The kit also holds cases that
must fail, so a runner that stops failing is noticed.

`docs/protocol.md` describes the endpoints, objects and constants in plain
words. It is generated from the contract, so do not edit it by hand.

The wording lint checks files for the app and host names listed in the
`AUDIMUS_FORBIDDEN_TERMS` secret. On a pull request from a fork that secret is
withheld, so the scan is skipped with a warning and a maintainer runs it before
merging. On a personal fork's own pushes the secret is also missing, and CI
fails the wording lint on purpose until the fork sets its own
`AUDIMUS_FORBIDDEN_TERMS` secret.

### Trying a client by hand

`tools/dev_server/dev_server.py` is a small server for the client protocol that
needs only Python 3. It accepts reports and attachments, answers status requests
(one at a time and in a batch) and prints what it receives, keeping everything in
memory:

```sh
python3 tools/dev_server/dev_server.py --port 8787
```

Point a client's `endpoint` at `http://127.0.0.1:8787`. It has no authentication
and no limits beyond the protocol's, so keep it on loopback unless you mean
otherwise. The options for a fixed receipt status, failing the first posts,
refusing reports and switching off the batch route are listed by `--help` and
described in `clients/dart/README.md`.

## Using it

Create one client when your app starts, with your configuration, your storage
and your transport, and keep it for the life of the app:

```dart
final client = AudimusClient(
  config: AudimusConfig(
    app: 'example-app',
    appVersion: '1.0.0',
    platform: ReportPlatform.android,
    endpoint: 'https://feedback.example.net',
    githubRepo: 'example-org/example-app',
    installId: installId,
  ),
  store: yourStore,
  send: yourTransport,
);
```

`installId` is a random id your app makes once on the device and keeps in its own
storage, not a fixed string.

Then open the sheet, show its state, and submit. `clients/dart/README.md` lists
what your screen must do before you ship (the public notice, the crash-report
question and the opt-in ticks), and `clients/dart/example/main.dart` is a small
program that runs without a network. `docs/adr/` explains why the pieces are the
way they are, and `contract/conformance/README.md` describes the scenario format
if you are writing a client in another language.

## Contributing

Ideas, bug reports and pull requests are all welcome. Please open an issue
first for anything big, so we can talk it through. Changes to the contract come
with regenerated output and updated vectors in the same commit, and a decision
record when they change a decision.

## Licence

Apache-2.0. See [LICENSE](./LICENSE). Security reports: see
[SECURITY.md](./SECURITY.md).
