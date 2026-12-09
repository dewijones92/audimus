## 0.1.0

The first release. It has not been published yet.

- A feedback sheet, `showAudimusSheet`, with `AudimusButton`,
  `AudimusItemTarget` and `AudimusSettingsSection` to open it and to show what
  was sent. All wording comes from the kit's strings.
- `AudimusPresentation`: builders for the sheet presenter, header, card, button
  and row, each told a tone, so an app keeps its own look. Material defaults are
  provided.
- `AudimusRuntime`: sends what is waiting at launch, when the app returns to the
  front, when the connection comes back and on a poll, and keeps the status for
  the screen.
- Crash capture with `runAudimusGuarded`, `CrashCapture` and
  `installCrashHandlers`, the ask-once choice, and a crash kept for the next
  start in `PendingCrashStore`.
- A file store and an IndexedDB store behind `openAudimusStore`, a request
  sender for each behind `sendAudimusRequest`, and a connectivity check and an
  online listener.
- Screenshots of the app with `captureBoundaryScreenshot`, an anonymous install
  id with `audimusInstallId`, and diagnostics with `buildAudimusDiagnostics`.
- `AudimusSetup` and `createAudimusRuntime` wire it all from an endpoint and the
  app's identity. An empty endpoint turns the feature off.
- Depends on `audimus` 0.2.0 or later in the 0.2 series.
