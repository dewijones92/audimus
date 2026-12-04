# 7. Crash reports are sent automatically only after an ask-once choice

- Status: Accepted
- Date: 2026-12-04

## Context

Crash reports are valuable, but sending technical data without being asked is not
acceptable.

## Decision

- Dewi decided on 2026-12-04 that consent is asked once.
- The choice is `CrashChoice`: unset, always or never. It is stored, and it can
  be changed in the app's settings.
- `sendCrashAutomatically` does nothing unless the choice is always.
- An automatic report is marked `automatic: true` with the `crash` entry point,
  carries no note, and has consent for diagnostics and screenshots off.
- A person can still write a crash note by hand through the sheet, which is an
  ordinary report.

## Consequences

- Nothing is sent without a clear yes.
- The question and its answers are wording in the contract, so every app asks it
  the same way.
