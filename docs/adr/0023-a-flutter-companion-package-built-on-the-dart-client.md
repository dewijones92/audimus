# 23. A Flutter companion package built on the Dart client

- Status: Accepted
- Date: 2026-12-09

## Context

The Dart client is headless (see [ADR 3](0003-headless-clients-with-injected-storage-and-transport.md)):
an app supplies a store, a transport and its own screen. In a Flutter app that
leaves the same glue to be written every time: a file store and a web store, a
request sender for each, a runtime that sends what is waiting when the app
starts, comes back to the front, regains a connection or reaches a poll, the
sheet, a button and a settings row, a screenshot, crash capture with the
ask-once choice and a crash kept for the next start, and the start-up that wires
it together.

One app had already written that glue. It was the starting point for this
package, and what it does that is not specific to that app was kept.

The repository owner asked for the package, to be built from that glue, with
everything app-specific turned into a parameter or a builder, and without being
published, committed or pushed yet.

## Decision

- A new package, `audimus_flutter`, lives in `clients/dart_flutter/`. It has its
  own version and changelog, starting at 0.1.0, and depends on the published
  `audimus: ^0.2.0` and on Flutter. It has no other dependency.
- The repository has no earlier case of one package referring to another by
  path, so local development uses a `pubspec_overrides.yaml` with a path
  override to `../dart`. It is gitignored, left out of the published archive by
  `.pubignore`, and absent in CI, which therefore builds against the published
  kit. `CLAUDE.md` says how to use it.
- Behaviour that differs between the web and everything else is chosen with
  conditional imports on `dart.library.js_interop`: the store (a file per key,
  written through a temporary file and a rename, or IndexedDB through
  `dart:js_interop`), the request sender (`HttpClient` or `fetch`) and the
  connectivity check. If IndexedDB cannot be opened, the web store falls back to
  the kit's `MemoryStore` and logs it. Neither request sender follows a redirect
  (`followRedirects` off, `redirect: 'manual'`), so a report is never sent on to
  another host; a redirect reads as a failed attempt and the note is kept.
- The package asks for nothing the app has to give it a package for. The app
  passes a directory resolver for the file store, a function that opens a link, a
  function that names the current route and a function that adds its own
  diagnostics. The package depends on no routing, state management, link
  opening, path lookup or device information package.
- `lib/audimus_flutter.dart` exports a fixed list of names with `show`: the API
  in the README, and the callback types it uses. Everything else in `lib/src` is
  internal, and the package's own tests import it from there.
- All wording comes from the kit's `AudimusStrings`. The package contains none.
- The look is the app's to set. `AudimusPresentation` holds a presenter for the
  sheet and builders for a header, a card, a button and a row, each told a tone
  (`primary`, `caution` or `neutral`) and not a colour. Material defaults are
  provided, so an app that passes nothing still gets a working sheet.
- The package's own keys in the store start with `audimus.flutter.` (the install
  id and the crash kept for the next start), so they cannot meet the kit's keys.
- The crash flow keeps the rules of [ADR 7](0007-crash-reports-are-sent-only-after-an-ask-once-choice.md).
  With no choice, the crash is kept on the device and the person is asked, on the
  next start if need be, and choosing never deletes the kept crash and resets the
  prompt. When crash reports are on (always, or yes in the crash sheet) the stack
  trace goes into the private report that `sendCrashAutomatically` saves, and
  private reports are never public (ADR 6). In a sheet it goes into the
  diagnostics attachment only when the person ticks diagnostics, never into the
  sheet state or the note. A crash prompt is resolved only once its sheet was
  shown.
- An entry point is hidden, and does nothing, when there is no runtime. Start-up
  returns no runtime for an empty endpoint, so an app can ship the code and turn
  the feature on with a build setting.
- These stay with the app: its name, identifier, version, build and endpoint; its
  theme and its own widgets; where the button, the item targets and the settings
  row are placed; routing; analytics; opening links; choosing the storage
  directory; any support row of its own; device information; and what it adds to
  diagnostics.
- The hand-written code carries no comments, as in the kit. The package has an
  example and a README.
- CI has a `dart-flutter` job that checks formatting, analyses with
  `--fatal-infos`, runs the tests
  (the web store also in Chrome), analyses the example and runs a publish dry
  run. The Flutter version is the one the other jobs use.
- A release follows [ADR 13](0013-publish-the-dart-client-to-pub-dev.md): bump
  `version`, add the changelog entry, run the checks and the dry run, publish by
  hand, tag the commit. This package has not been published.

## Consequences

- An app that wants the feedback sheet adds two packages and a few lines, and
  keeps its own look by passing builders.
- The two packages are versioned apart. A change to the kit that the companion
  needs means a kit release first, then a companion release that raises the
  constraint on `audimus`.
- CI tests the companion against the published kit, not the one in the tree, so a
  kit change that is not yet released is not covered by that job until it is.
- The hand-written public API has no doc comments, as in the rest of the
  repository, so the documentation score pub.dev gives this package may be lower
  than the kit's, where the doc comments are generated from the contract. The
  README carries the explanation. No pana check is set for this package.
- The web store and the web request sender are exercised only in Chrome under
  CI. Other browsers are not covered.
- The tests are the originating app's feedback tests, made generic. Tests tied to
  that app's own widgets and state management were not carried over.
