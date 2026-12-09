# 4. The outbox: disk first, delete on a confirmed receipt, no attempt cap

- Status: Accepted
- Date: 2026-12-04

## Context

A person who takes the time to write a note must not lose it to a dropped
connection, a lost reply or a slow server. Experience with an upload queue in a
sibling project showed the failure modes: a reply lost after the server had
stored the item, a captive page that answers 200, retries that gave up too soon,
and a flat battery from tight loops.

## Decision

- A note is written to the store before any request. The note is written first
  and its attachments after.
- An entry is deleted only on a 2xx whose JSON body has a non-empty string `id`,
  on a final JSON refusal (ADR 5), or, for an attachment, when its note was
  refused. Resending after a lost reply is safe because every request carries an
  `Idempotency-Key` and the server answers a repeat with the same report.
- Drain order: notes before attachments. Within each group, an entry that is not
  waiting out a backoff goes before one that is, then newest first, ties broken
  by key in code point order. An attachment is eligible only once its note has
  left the outbox. Without the backoff rule, a newer entry that can never
  succeed sorts ahead of older ones, takes the pass's two failures every time
  and starves them; with it, such an entry is tried last until its backoff ends.
- An entry is claimed before it is sent and released afterwards. A claimed entry
  cannot be withdrawn (ADR 22), so a withdrawal cannot race a send. A request for
  a pass that arrives while one is running is remembered, and one more pass runs
  when the first ends, so a note saved during a pass is not left waiting for the
  next trigger.
- When the endpoint is not usable (ADR 20) the pass stops at once with
  `DrainStop.notConfigured`, sends nothing and counts no attempt. An automatic
  report is checked against the crash choice again just before it is sent, and
  once more after it has been claimed, and is dropped unsent unless the choice is
  still always (ADR 7). The second check narrows the window in which the choice
  changes after the first read and `setCrashChoice` has to skip the claimed
  entry, so an automatic report is not started after `never`. It cannot stop a
  request that has already started. An entry whose body is missing from the
  store is dropped with a log line.
- There is no attempt cap. Backoff is 30 seconds doubled each failure, capped at
  six hours, and a `Retry-After` longer than that wins.
- An offline try is counted separately, sets no backoff and ends the pass at
  once. Two consecutive other failures end a pass. A pass has a 480 second
  budget. Only the background trigger respects the backoff time; the launch, tap,
  network-restored and after-send triggers always get a try.
- A refused note drops its attachments. An attachment whose parent is refused is
  dropped without a request. An attachment whose note was in the pass's list and
  is gone with no receipt is dropped as a withdrawn note's, unless that note was
  delivered earlier in the same pass, because a delivered note's receipt can be
  dismissed or pruned during the pass. An attachment whose note was never in the
  pass's list, such as one delivered by an earlier pass, is sent. The refused note's receipt keeps the person's words and the server's reason,
  cut to 500 characters, so the app can show both (ADR 22).
- Each entry is kept as a small metadata record and a separate body, so a pass
  reads only the metadata and one body at a time (ADR 17).
- Request timeouts scale with size: 30 seconds plus one second per 4 KiB,
  between 45 and 360 seconds.
- The design came from the master plan and its lessons from a sibling uploader.
  The orphan rule, the tie break, the `Retry-After` handling and always applying
  gzip when an encoder is supplied were chosen in Phase A and are open to review.

## Consequences

- A note is delivered eventually or the person is told it was refused.
- A response that can never succeed (for example an HTML 413 from a proxy) is
  retried for ever at the longest backoff. This is deliberate, because only our
  own server may say no for good (ADR 5).
- The crash flow writes the note and then its attachments in separate steps, so
  a crash between them can leave a note without its attachments. The note is
  kept.
