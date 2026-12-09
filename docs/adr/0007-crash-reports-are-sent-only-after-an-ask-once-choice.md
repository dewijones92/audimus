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
  carries no note, has consent for diagnostics and screenshots off, and asks to
  be kept private (ADR 6).
- The choice is read again at each point it matters (updated 2026-12-08). If it
  cannot be read, `sendCrashAutomatically` sends nothing and logs why. Switching
  to never deletes automatic reports still waiting in the outbox, and a pass
  drops an automatic report unsent unless the choice is still always, so a
  report queued under always is not started after the person has said never. A
  request that has already started cannot be stopped.
- A crash sheet opens with the prefilled wording in the note. It cannot be sent
  until the person has changed that wording, because a note that only repeats the
  prefill tells the app nothing the automatic route would not.
- A person can still write a crash note by hand through the sheet, which is an
  ordinary report.

## Consequences

- Nothing is sent without a clear yes.
- The question and its answers are wording in the contract, so every app asks it
  the same way.
