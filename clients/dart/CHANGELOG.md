## 0.2.0

This release changes the public API and the storage layout. While the major
version is 0 that is allowed, and the list below says what to change in your app.
Read it before you upgrade. A store written by 0.1.0 is moved to the new layout
the first time the new client opens it, and a move that is interrupted or fails
is tried again at the next start rather than given up on (see "Storage"). The
move can still drop a receipt that was already unreadable, an old record that a
new-layout record already supersedes (or whose note was already delivered), and
a body left with no entry by an interrupted write. It throws away nothing else.
A store that has been moved cannot be read by 0.1.0.

### Breaking changes and how to migrate

- **The endpoint must be usable.** It must be `https://` with a host, or `http://`
  to `localhost` or `127.0.0.1`. An empty, insecure (plain `http` to another host)
  or invalid endpoint now sends nothing: `drain` stops with the new
  `DrainStop.notConfigured` and `refreshReceipts` makes no request, and the notes
  stay saved. Move to `https`. For an Android emulator, use
  `adb reverse tcp:<port> tcp:<port>` and `http://127.0.0.1:<port>` instead of
  `http://10.0.2.2:<port>`. `AudimusConfig.endpointStatus` and
  `AudimusClient.endpointStatus` return an `EndpointStatus` (`ready`,
  `notConfigured`, `insecure`, `invalid`), and `endpointStatusOf` is the same rule
  for a bare string. Add `DrainStop.notConfigured` to any exhaustive `switch` over
  `DrainStop`. After the host an endpoint may have a port from 1 to 65535 and a
  path, but not a query string (`?`) or a fragment (`#`): the client adds its own
  paths, so either would swallow them, and the endpoint is `invalid`. When
  sending is not set up, `afterSubmit` returns the new
  `sheetSavedNotConfigured` ("Saved on this device. Sending isn't set up in this
  build.") and not `sheetSavedOffline`; add that getter if you implement
  `AudimusStrings` yourself.
- **`SheetState.open` needs a `reportKey`.** `AudimusClient.openSheet` mints it, so
  code that opens sheets through the client changes nothing. Code that calls
  `SheetState.open` directly (mostly tests) must pass `reportKey:`. Sending the
  same sheet twice makes one report.
- **`SubmitResult` has `skipped`.** An attachment over its byte limit (a
  screenshot over 2,097,152 decoded bytes, diagnostics over 65,536 bytes of
  canonical JSON), or one that cannot be written, is left out and listed in
  `skipped` as a `SkippedAttachment` with a `SkipReason` (`tooLarge`,
  `notSaved`). The note is still saved. Show the person what was left out.
- **`ReceiptState.closed` and `ReceiptStatus.closed` are new.** Add them to any
  exhaustive `switch`. `ReceiptState.closed` is final and has its own wording,
  `receiptClosed`, in `AudimusStrings`. If you implement `AudimusStrings`
  yourself, add that getter.
- **`Receipt` has `note` and `refusal`.** A refused receipt keeps the person's
  words and the server's reason (cut to 500 characters). `Receipt.toJson` and
  `fromJson` carry both. Show them if you like. `dismissReceipt(key)` removes a
  receipt.
- **A status the client does not recognise no longer resets a receipt.** `unknown`
  now leaves the receipt in the state it was in, where 0.1.0 showed "checking".
  `queued` and `held` still read as "checking".
- **Status failures have reasons.** A failed status request is `notFound` for a
  404, `serverError` for a 5xx and `unrecognised` for anything else, in
  `StatusUnavailable.reason` and `BatchUnavailable.reason`. 0.1.0 reported
  `unrecognised` for all of them.
- **`OutboxEntry` holds metadata only.** It has no `body` or `bytes`, and has
  `bodyBytes`, `automatic` and `isWaitingOut(nowMs)`. `Outbox.put` takes the entry
  and the body: `put(entry, body)`, and `readBody(key)` returns the body. Code
  that built entries by hand must change. Most apps never do.
- **The storage layout changed.** Each entry is now `audimus.entry.<key>` plus
  `audimus.body.<key>`, each receipt is `audimus.receipt.<key>`, and
  `audimus.layout` holds `2`. Code that reads the store directly, such as a test
  that looked under `audimus.outbox.` or `audimus.receipts`, must look under the
  new prefixes (`Protocol.storageEntryPrefix`, `storageBodyPrefix`,
  `storageReceiptPrefix`). `Protocol.storageOutboxPrefix` and
  `Protocol.storageReceipts` now name only the old keys the migration reads.
- **`Drainer`'s constructor has new required parameters** (`consent` and
  `endpoint`, and an optional `onChange`). Apps that use `AudimusClient` are not
  affected.
- **`GzipEncoder` may return a `Future`.** Its type is now
  `FutureOr<List<int>> Function(List<int>)`, so an encoder can compress off the
  main isolate. An existing synchronous encoder still works. If the encoder
  throws, the request is sent uncompressed and the log says so.
- **Canonical JSON accepts doubles.** `canonicalJson` writes a double the way
  JavaScript does (`0.82`, `100`, `1e+21`, `1e-7`) and accepts any map with string
  keys. It rejects NaN, the infinities, integers beyond ±9007199254740991,
  non-string keys and a map or list that contains itself, with an
  `ArgumentError`. A value in the note itself that cannot be written makes
  `submit` throw `SaveFailedException`. A value in diagnostics, or a screenshot
  that cannot be written, does not throw: that attachment is left out and
  `SubmitResult.skipped` lists it as `notSaved` (or `tooLarge`), and the note is
  still saved. Bodies saved by 0.1.0 are unchanged. A whole number beyond the
  safe range is a double on JavaScript and cannot be told from one, so
  dart2js writes it by the double rules where the Dart VM rejects an integer of
  that size.
- **A crash sheet is private.** For a sheet opened with a `CrashInfo`,
  `publicNoticeRequired`, `githubLinkVisible` and `keepPrivateVisible` are all
  false, and the report is marked `keepPrivate`, on a trusted device and on one
  that is not. `canSend` is false until the person has changed the prefilled
  words.
- **Automatic reports are marked `keepPrivate`.** `sendCrashAutomatically` sets
  `keepPrivate: true`, and `clientVersion`, on every automatic report. It reads
  the crash choice inside its error handling: if the read fails, it sends nothing
  and logs why.
- **Switching the crash choice from `always` drops waiting automatic reports.**
  `setCrashChoice` deletes automatic reports still in the outbox when the choice
  is not `always`, and a pass checks the choice again before it sends one and
  once more after it has claimed the entry, so a report queued under `always` is
  not started after `never`. A request that has already started cannot be
  stopped.
- **Receipt refresh has a budget.** `refreshReceipts` stops after two failures in
  a row, when offline, and when the pass budget (480 seconds) runs out. It asks
  about only the receipts that are still open, and 50 at a time in one request
  when the server offers `POST /v1/status`. When the server answers 404 it falls
  back to one request each for good, and when it answers something that is not a
  batch reply it does so for that refresh only. A batch reply that leaves out
  some reports leaves those receipts as they were. A transport that answers every
  POST with the same reply, as an old example did, therefore still works.
- **Drain order changed.** Within notes and within attachments, an entry that is
  not waiting out a backoff now goes before one that is, so an entry that can
  never succeed cannot starve older ones.
- **Item, version and attachment fields are cut to their limits.** `appVersion`,
  `build`, `osVersion`, `installId`, `clientVersion` and a screenshot's name and
  media type are cut to the schema limits when a report is saved, and an item's
  title is cut in the GitHub link too.

### New

- `withdraw(key)` takes back a waiting note. It removes the attachments first and
  the note last, and a pass that had already listed them does not send the
  attachments of a note withdrawn in the meantime. A note the same pass
  delivered keeps its attachments even if its receipt is dismissed during the
  pass.
- `afterSubmit(submitted, drained)` chooses `sheetThanks`, `sheetSaved`,
  `sheetSavedOffline` or `sheetSavedNotConfigured` and gives the receipt line.
- `changes`, a stream that fires when the outbox or the receipts change, and
  `dispose()`.
- `clientVersion` on every report (`audimus-dart/0.2.0`) and `audimusClientId`.
- A note submitted while a pass is running goes out in one more pass straight
  after it.
- `DrainStop.notConfigured`, `EndpointStatus` and `endpointStatusOf`.
- `reportPublicFields`, the fields of a report that can reach the public issue,
  generated from the schema's `x-public` marking (also in the TypeScript, Kotlin
  and Python output).
- Strings and generated documentation for the new states and statuses.

### Storage

The first time a client opens a store written by 0.1.0 it moves every outbox
entry and receipt to the new layout and then writes the layout marker.

- An old key is deleted only after the new keys are written. If a write or delete
  fails, for example because the disk is full, the move stops, the marker is not
  written and the rest is tried again at the next cold start.
- An old outbox entry that cannot be read is logged, counted and left where it
  was. It does not stop the rest, and nothing deletes it.
- Receipts were one list in 0.1.0. The list is deleted only after every receipt
  in it that could be read has been written. A receipt inside the list that
  cannot be read goes with the list, and the log says how many. A list that is
  not JSON at all is left in place.
- A record whose new-layout record already exists, or whose note was already
  delivered, is not written again, so a repeated move cannot bring a delivered
  note back or reset a receipt.
- The old keys are checked at every cold start, not only the first. If you roll
  back to 0.1.0 and then upgrade again, notes the old build saved in between are
  moved at the next start. They are not visible to 0.2.0 until then, and 0.1.0
  cannot see notes saved by 0.2.0.
- A body in the store with no entry, left by a write that stopped halfway, is
  removed at the same time.

### Server and contract

- New `closed` status, and a new optional `POST /v1/status` batch route. A server
  that does not offer the batch route keeps working: it answers 404 and the client
  falls back.
- The contract says a server never posts an automatic report, a report of kind
  `crash` or a report with `keepPrivate` true as a public issue.
- New protocol constants for the size limits, the endpoint rule, canonical numbers
  and the storage layout. See `docs/protocol.md`.
- New conformance vectors (`numbers.json`, `endpoint.json`) and scenarios, and the
  Dart runner understands the new ops.
- The dev server in the GitHub repository enforces the request and unpacked size
  limits, answers the batch route and never publishes a private report or gives
  it an issue URL, whatever `--status` says.

## 0.1.0

- First release: a headless client that saves each note to the device before sending and keeps it, with no cap on attempts, until the server accepts it or refuses it for good.
- Includes the outbox, the send pass, receipts, the feedback sheet state, the crash-report consent flow and the public issue text, all built from the shared contract.
