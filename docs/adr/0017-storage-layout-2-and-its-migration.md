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
- The first use of a client moves the old layout across. It moves each
  `audimus.outbox.<key>` entry into the two new keys, recognising an old
  automatic report from `automatic: true` in its body, moves each receipt of the
  old list to its own key, deletes the old keys it has moved, and then writes the
  marker.
- The migration is crash-safe and can be run again. An old key is deleted only
  after both new keys are written. A key whose new-layout record already exists,
  or that already has a receipt because it was delivered, is not written again:
  the old copy is dropped instead, so a re-run never resurrects a delivered note
  or resets a receipt's state.
- Two kinds of trouble are told apart. A record that cannot be read is logged,
  counted and left where it was, and it does not stop the rest or the marker. A
  write or delete that fails stops the migration at once, the marker is not
  written, and the whole thing is tried again at the next cold start. An old
  receipts list is deleted only after every receipt in it that could be read has
  been written. A receipt inside a readable list that cannot itself be read is
  dropped with the list and counted. A list that is not JSON at all is left in
  place.
- The old prefixes are looked at on every cold start, not only when the marker is
  missing. A 0.1.0 build that was rolled back to and then upgraded again may have
  written notes under the old keys after the marker was set, and the next start
  moves them. The same pass removes an `audimus.body.<key>` that has no entry, the
  leftover of a write that stopped between the two keys. It costs one key listing
  of each old prefix and one read of the old receipts key.
- The key names, the layout number and the number of receipts kept are in the
  contract (`storage` in `protocol.v1.json`), so every client uses the same ones.
- `audimus.prefs.diagnostics` and `audimus.prefs.crashChoice` are unchanged.

## Consequences

- Listing the outbox no longer reads bodies, so the cost of a pass does not grow
  with the size of what is waiting.
- A store written by 0.2.0 is not readable by 0.1.0. A rollback to 0.1.0 would
  not see notes saved under layout 2, and that is part of the 0.2.0 changelog.
  Notes the rolled-back build saves go to the old keys. They wait there, unseen
  by 0.2.0 until the next cold start after the upgrade, which moves them.
- `OutboxEntry` holds metadata only, and `Outbox.put` takes the body as a
  separate argument.
