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
- The note has a length limit, with a friendly message when it is exceeded.
- `SheetState` is immutable, and `canSend` is derived from it: there must be a
  note within the limit, and any email given must be valid.

## Consequences

- No one shares a screenshot by accident.
- The sheet state is a plain value, so every rule is covered by unit tests.
