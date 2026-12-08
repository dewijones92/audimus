# 9. Tick boxes and the item chip

- Status: Accepted
- Date: 2026-12-04

## Context

The sheet has to be quick to use and honest about what is shared.

## Decision

- Dewi decided the tick rules on 2026-12-04. The screenshot tick always starts
  off. The diagnostics tick starts from the last choice the person made, which is
  remembered each time they send.
- An "about this item" chip is attached only when the sheet is opened from an
  item. The chip is removable. Dewi accepted this on 2026-12-04 ("Yeah, all
  sounds good").
- The item's kind, id and title are cut to the schema limits (64, 200 and 200
  code points) when the report is saved, as the exception and stack trace are,
  so an over-long value cannot get the whole report refused. Proposed in a
  review of the client.
- The other long fields of a report are cut the same way when it is saved:
  `appVersion`, `build`, `osVersion`, `installId` and `clientVersion` to 64 code
  points, and a screenshot's name and media type to 200 and 100.
- Attachments have byte limits as well (ADR 21), and an attachment over its limit
  is left out and reported to the app.
- Each sheet has the report key it will send with, chosen when it is opened.
  Sending the same sheet twice, such as a double tap on Send, makes one report.
- The note has a length limit, with a friendly message when it is exceeded.
- `SheetState` is immutable, and `canSend` is derived from it: there must be a
  note within the limit, and any email given must be valid.

## Consequences

- No one shares a screenshot by accident.
- The sheet state is a plain value, so every rule is covered by unit tests.
