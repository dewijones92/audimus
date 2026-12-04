# audimus

A headless Dart client for in-app feedback and crash reports. A person writes a
note, optionally adds a screenshot or diagnostics, and the client saves it to the
device first and keeps trying to send it. There is no cap on attempts. The saved
copy is removed only when the server accepts the note or refuses it for good, and
a refused note stays in `receipts()` as refused, so your app can tell the person.

The client is headless: it has no user interface, no `dart:io` and no platform
code. Your app supplies three things:

- **Storage**: an `AudimusStore`, a small key and value store.
- **Transport**: a `SendFunction`, which takes one `TransportRequest` and returns
  one `TransportResponse`. When the device has no connection, throw an
  `OfflineException`, because the client treats that differently from a timeout.
- **User interface**: your own screen, driven by an immutable `SheetState`.

Gzip, the clock, the random source and the log are optional extras you can pass
in as well.

## Usage

```dart
import 'package:audimus/audimus.dart';

Future<void> sendFeedback(AudimusStore store, SendFunction send) async {
  final client = AudimusClient(
    config: const AudimusConfig(
      app: 'your-app',
      appVersion: '1.0.0',
      platform: ReportPlatform.android,
      endpoint: 'https://feedback.example.net',
      githubRepo: 'your-org/your-app',
      installId: 'a stable random id for this install',
    ),
    store: store,
    send: send,
  );

  var sheet = await client.openSheet();
  sheet = sheet.withNote('The lesson list is hard to read in the dark.');

  if (sheet.canSend) {
    await client.submit(sheet);
    await client.drain(DrainTrigger.afterSend);
  }
}
```

`submit` writes the note to your store and throws a `SaveFailedException`, with
wording ready to show, if it cannot. `drain` makes one pass over everything
waiting to be sent. Run it again on `DrainTrigger.launch`,
`DrainTrigger.networkRestored` and the other triggers so that notes saved while
offline still get out. `receipts()` lists what has become of each note, and
`sendCrashAutomatically` sends a crash report only after the person has chosen
`CrashChoice.always`.

For tests, `MemoryStore` is an in-memory `AudimusStore`.

## Conformance

The wording, constants and data types in this package are generated from a shared
contract. The package is run against the shared conformance vectors and scenarios
in the repository's continuous integration.

## More

- [Repository and overview](https://github.com/dewijones92/audimus#readme)
- [The contract and conformance kit](https://github.com/dewijones92/audimus/tree/main/contract)
- [Architecture decisions](https://github.com/dewijones92/audimus/tree/main/docs/adr)

Licensed under Apache-2.0. See [LICENSE](LICENSE).
