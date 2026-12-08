# audimus

A headless Dart client for in-app feedback and crash reports. A person writes a
note, optionally adds a screenshot or diagnostics, and the client saves it to the
device first and keeps trying to send it. There is no cap on attempts. The saved
copy is removed only when the server accepts the note or refuses it for good, and
a refused note stays in `receipts()` as refused, among the newest 200 receipts,
so your app can tell the person.

The client is headless: it has no user interface, no `dart:io` and no platform
code. Your app supplies three things:

- **Storage**: an `AudimusStore`, a small key and value store.
- **Transport**: a `SendFunction`, which takes one `TransportRequest` and returns
  one `TransportResponse`. When the device has no connection, throw an
  `OfflineException`, because the client treats that differently from a timeout.
- **User interface**: your own screen, driven by an immutable `SheetState`.

Gzip, the clock, the random source and the log are optional extras you can pass
in as well.

## Before you ship

The client holds the rules, but only your screen can show wording and ask
questions, so your app must do these:

- **Say that notes are public.** A note becomes a public GitHub issue. Whenever
  `SheetState.publicNoticeRequired` is true, show `client.strings.sheetPublicNotice`
  on the sheet before the person can send.
- **Show the keep-private tick.** Whenever `SheetState.keepPrivateVisible` is true,
  show a tick labelled `client.strings.sheetKeepPrivate`, bound to
  `SheetState.keepPrivateTicked`, and pass its result to `withKeepPrivate`.
  It starts on for a trusted device, and while it is on the
  public notice is not required, so the person must be able to see it and turn
  it off.
- **Ask before sending crash reports automatically.** Call
  `shouldAskCrashQuestion()` and, if it is true, ask once with the `askOnce`
  wording (`askOnceQuestion`, `askOnceDetail`, `askOnceYes`, `askOnceNo`), then
  store the answer with `setCrashChoice(CrashChoice.always)` or
  `setCrashChoice(CrashChoice.never)`. Let the person change it later in your
  settings (`askOnceSettingsLabel`, `askOnceSettingsOn`, `askOnceSettingsOff`).
  `sendCrashAutomatically` only saves a report to the outbox, and only once the
  choice is `CrashChoice.always`. Nothing leaves the device until `drain` runs.
- **Keep diagnostics and screenshots opt-in.** Offer them as ticks
  (`sheetTickDiagnostics`, `sheetTickScreenshot`) and pass the result to
  `withDiagnostics` and `withScreenshot`. The screenshot tick always starts off
  and is not remembered. The diagnostics tick starts from the choice the person
  made when they last sent a note. Pass the screenshots and the diagnostics to
  `submit` as well: they are saved only when their tick is on.
- **Show a failed save.** `submit` throws a `SaveFailedException` when the note
  could not be saved to the device. Show its `message`: the note was not kept.
- **Keep one client.** Only one `drain` runs at a time. A second `drain` that
  starts while another is running stops at once with `DrainStop.alreadyRunning`
  and sends nothing. The guard belongs to the client, which is why your app
  keeps one client for its whole life.

## Usage

Create one client when your app starts and keep it for the life of the app, so
that every send and every `drain` goes through the same outbox.

```dart
import 'package:audimus/audimus.dart';

AudimusClient createFeedbackClient({
  required AudimusStore store,
  required SendFunction send,
  required String installId,
}) {
  return AudimusClient(
    config: AudimusConfig(
      app: 'example-app',
      appVersion: '1.0.0',
      platform: ReportPlatform.android,
      endpoint: 'https://feedback.example.net',
      githubRepo: 'example-org/example-app',
      installId: installId,
    ),
    store: store,
    send: send,
  );
}

Future<void> sendFeedback(AudimusClient client, String note) async {
  var sheet = await client.openSheet();
  sheet = sheet.withNote(note);

  if (sheet.canSend) {
    await client.submit(sheet);
    await client.drain(DrainTrigger.afterSend);
  }
}
```

`installId` is a random id that your app generates once, on first run, and keeps
in its own storage (at most 64 characters, and never derived from the person).
It is not a fixed string. `example/main.dart` shows one way to make it.

`submit` writes the note to your store before anything is sent. `drain` makes
one pass over what is waiting. It tries each waiting item once and may stop
early: when the device is offline, after two failures in a row, or when the pass
runs out of its time budget. The `DrainResult` says which. The
`DrainTrigger.background` trigger also skips any item that is still waiting out
its backoff, and the other triggers try every item. Attachments wait until their
note has been accepted. Run `drain` again on `DrainTrigger.launch`,
`DrainTrigger.networkRestored` and the other triggers so that notes saved while
offline still get out.

`receipts()` lists what has become of each note. A note that has been accepted
stays at "checking" until `refreshReceipts()` learns more. That call asks the
server how the note is getting on, and a status of queued, held or unknown still
reads as "checking", so call it when the person opens the list of their notes.
`receiptText(receipt)` gives the wording to show for each one.

For tests, `MemoryStore` is an in-memory `AudimusStore`.

## Trying it against a local server

The repository has a small server for the client protocol, `tools/dev_server/dev_server.py`. It needs only Python 3. Run it from a checkout of the repository:

```sh
python3 tools/dev_server/dev_server.py --port 8787
```

Then point the client at it. The `endpoint` is only a prefix for the protocol paths, so a plain `http` address works:

```dart
AudimusConfig(
  app: 'example-app',
  appVersion: '1.0.0',
  platform: ReportPlatform.android,
  endpoint: 'http://127.0.0.1:8787',
  githubRepo: 'example-org/example-app',
  installId: installId,
)
```

From an Android emulator use `http://10.0.2.2:8787`, and start the server with `--host 0.0.0.0` when the client runs on another device. Your `SendFunction` and your platform must allow cleartext `http` to that address.

The server prints each request it gets: the app, version, platform, kind, a preview of the note and whether consent was given. It keeps what it stores in memory. Options let you watch the awkward paths: `--status queued|held|live|shipped|unknown` sets what every status request says, `--fail-first 2` answers the first two posts with an HTML 503, `--refuse reason` makes it refuse every report for good, and `--save-to folder` also writes each body to a file. Run it with `--help` for the full list.

## Conformance

The wording, constants and data types in this package are generated from a shared
contract. The package is run against the shared conformance vectors and scenarios
in the repository's continuous integration.

## More

- [Repository and overview](https://github.com/dewijones92/audimus#readme)
- [The contract and conformance kit](https://github.com/dewijones92/audimus/tree/main/contract)
- [Architecture decisions](https://github.com/dewijones92/audimus/tree/main/docs/adr)

Licensed under Apache-2.0. See [LICENSE](LICENSE).
