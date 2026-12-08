# 17. Storage layout 2, and the one-time move from layout 1

- Status: Accepted
- Date: 2026-12-08

## Context

Layout 1 (package 0.1.0) kept each outbox entry as one JSON value that held its
whole body, and all receipts as one JSON list under one key. Listing the outbox
read every body, including screenshots of up to 2 MiB each, and one malformed
receipt made the whole list unreadable, so every receipt was lost.

## Decision

- Each outbox entry is stored under two keys. `audimus.entry.<key>` holds a small
  metadata record (kind, path, creation time, size of the body, attempts, backoff
  and the rest) and `audimus.body.<key>` holds the body. A pass reads the
  metadata of every entry and the body of one entry at a time.
- Each receipt is stored under its own key, `audimus.receipt.<key>`. A record
  that cannot be read is logged and skipped, and it is left in place, so one bad
  record never removes the others.
- The marker `audimus.layout` holds the layout number, 2 for this layout. It is
  written last.
- The first use of a client on an older store runs the migration once. It moves
  each `audimus.outbox.<key>` entry into the two new keys, recognising an old
  automatic report from `automatic: true` in its body, moves each receipt of the
  old list to its own key, deletes the old keys it has moved, and then writes the
  marker.
- The migration can be interrupted and run again. An entry that is already moved
  is simply written again with the same content, and an old key is deleted only
  after both new keys are written. An old record that cannot be read is logged and
  left where it was, and it does not stop the rest.
- The key names, the layout number and the number of receipts kept are in the
  contract (`storage` in `protocol.v1.json`), so every client uses the same ones.
- `audimus.prefs.diagnostics` and `audimus.prefs.crashChoice` are unchanged.

## Consequences

- Listing the outbox no longer reads bodies, so the cost of a pass does not grow
  with the size of what is waiting.
- A store written by 0.2.0 is not readable by 0.1.0. A rollback to 0.1.0 would
  not see notes saved under layout 2, and that is part of the 0.2.0 changelog.
- `OutboxEntry` holds metadata only, and `Outbox.put` takes the body as a
  separate argument.
