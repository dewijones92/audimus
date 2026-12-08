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
  on the sheet before the person can send. A crash sheet is private, so for it the
  notice is not required, and neither the keep-private tick nor the GitHub link
  is shown.
- **Show the keep-private tick.** Whenever `SheetState.keepPrivateVisible` is true,
  show a tick labelled `client.strings.sheetKeepPrivate`, bound to
  `SheetState.keepPrivateTicked`, and pass its result to `withKeepPrivate`.
  It starts on for a trusted device, and while it is on the
  public notice is not required, so the person must be able to see it and turn
  it off. Automatic crash reports, reports of kind `crash` and reports that ask
  to be kept private are never posted publicly.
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
  could not be saved to the device, and throws nothing else for a value that
  cannot be written. Show its `message`: the note was not kept.
- **Say what was left out.** `SubmitResult.skipped` lists any screenshot or
  diagnostics that was not saved, because it was over its byte limit
  (`SkipReason.tooLarge`) or could not be written (`SkipReason.notSaved`). The
  note itself was saved. Tell the person.
- **Say what happened after sending.** Call `drain` and then
  `afterSubmit(saved, drained)`. It gives the message to show (`sheetThanks`,
  `sheetSaved`, `sheetSavedOffline` or `sheetSavedNotConfigured`) and the
  receipt line for the note.
- **Use an endpoint the client can send to.** The endpoint must be `https://`
  with a host, or `http://` to `localhost` or `127.0.0.1` for development. It may
  have a port from 1 to 65535 and a path, but no query string or fragment.
  Anything else leaves every note saved and sends nothing: `drain` stops with
  `DrainStop.notConfigured`. `client.endpointStatus` says which case it is
  (`ready`, `notConfigured`, `insecure` or `invalid`), so your settings can say so.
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
    final saved = await client.submit(sheet);
    final drained = await client.drain(DrainTrigger.afterSend);
    final after = await client.afterSubmit(saved, drained);
    showToast(after.message);
  }
}
```

`showToast` stands for however your app shows a short message.

`installId` is a random id that your app generates once, on first run, and keeps
in its own storage (at most 64 characters, and never derived from the person).
It is not a fixed string. `example/main.dart` shows one way to make it.

`submit` writes the note to your store before anything is sent, and it is safe to
call twice with the same sheet: a double tap on Send makes one report, because
each sheet has the key it will send with from the moment it is opened. `drain`
makes one pass over what is waiting. It tries each waiting item once and may stop
early: when the device is offline, after two failures in a row, when the endpoint
is not usable, or when the pass runs out of its time budget. The `DrainResult`
says which. Notes go before attachments, and within each group an item that is
not waiting out a backoff goes first, then the newest, so an item that keeps
failing cannot starve older ones. The `DrainTrigger.background` trigger also
skips any item that is still waiting out its backoff, and the other triggers try
every item. Attachments wait until their note has been accepted. A note saved
while a pass is running is sent by one more pass straight after it. Run `drain`
again on `DrainTrigger.launch`, `DrainTrigger.networkRestored` and the other
triggers so that notes saved while offline still get out.

`withdraw(key)` takes back a note that is still waiting, with its attachments and
its receipt. It returns false when the server already has the note or it is being
sent. `client.changes` is a stream that fires when the outbox or the receipts
change, and `dispose()` closes it.

`receipts()` lists what has become of each note. A note that has been accepted
stays at "checking" until `refreshReceipts()` learns more. That call asks the
server how the notes that are still open are getting on, 50 at a time in one
request when the server offers `POST /v1/status`, and one request each when it
does not. It stops after two failures in a row, when the device is offline and
when its time budget runs out. A status of queued or held reads as "checking",
`closed` is final, and a status the client does not recognise leaves the receipt
as it was. Call it when the person opens the list of their notes.
`receiptText(receipt)` gives the wording to show for each one. A refused note
keeps its text (`Receipt.note`) and the server's reason (`Receipt.refusal`) so
you can show both, and `dismissReceipt(key)` removes it.

For tests, `MemoryStore` is an in-memory `AudimusStore`.

## Storage

The client keeps one record under `audimus.entry.<key>` and one under
`audimus.body.<key>` for each waiting item, and one `audimus.receipt.<key>` for
each receipt. The first time a client opens a store written by 0.1.0, it moves
everything to this layout once and deletes the old keys it moved. An old record
that cannot be read is left where it was. A store that has been moved cannot be
read by 0.1.0.

## Upgrading from 0.1.0

[CHANGELOG.md](CHANGELOG.md) lists every breaking change in 0.2.0 and how to move
to it.

## Trying it against a local server

The repository has a small server for the client protocol, `tools/dev_server/dev_server.py`. It lives in the [GitHub repository](https://github.com/dewijones92/audimus/tree/main/tools/dev_server), not in this package, so clone the repository to use it. It needs only Python 3. Run it from the checkout:

```sh
python3 tools/dev_server/dev_server.py --port 8787
```

The server has no authentication and no limits beyond the protocol's, so keep it on loopback unless you mean otherwise.

Then point the client at it. The client accepts a plain `http` address only for `localhost` and `127.0.0.1`:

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

From an Android emulator, run `adb reverse tcp:8787 tcp:8787` and use `http://127.0.0.1:8787`, because the client refuses `http://10.0.2.2:8787` as insecure. A client on another device needs the server started with `--host 0.0.0.0`, and an `https` address in front of it, because the client refuses plain `http` to any other host; do that only on a network you trust, since the server has no authentication. Your `SendFunction` and your platform must allow cleartext `http` to the loopback address.

The server prints each request it gets: the app, version, platform, kind, a preview of the note and whether consent was given. It keeps what it stores in memory. It never publishes an automatic report, a crash report or a report that asks to be kept private. Options let you watch the awkward paths: `--status queued|held|live|shipped|closed|unknown` sets what every status request says, `--fail-first 2` answers the first two posts with an HTML 503, `--refuse reason` makes it refuse every report for good, `--no-batch` makes the batch status route a 404, and `--save-to folder` also writes each body to a file. Run it with `--help` for the full list.

## Conformance

The wording, constants and data types in this package are generated from a shared
contract. The package is run against the shared conformance vectors and scenarios
in the repository's continuous integration.

## More

- [Repository and overview](https://github.com/dewijones92/audimus#readme)
- [The contract and conformance kit](https://github.com/dewijones92/audimus/tree/main/contract)
- [Architecture decisions](https://github.com/dewijones92/audimus/tree/main/docs/adr)

Licensed under Apache-2.0. See [LICENSE](LICENSE).
