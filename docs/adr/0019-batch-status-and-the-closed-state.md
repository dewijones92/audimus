# 19. Receipts: one batch status request, and a closed state

- Status: Accepted
- Date: 2026-12-08

## Context

`refreshReceipts()` asked for each open receipt with its own request, had no time
budget, and went on after failures. An unrecognised status turned a receipt that
was live back into "being checked". A report that was looked at and closed
without a change had no state of its own.

## Decision

- A server may offer `POST /v1/status` (`paths.statusBatch`). The body is
  `{"reports":[{"id":"…"}]}` with at most 50 reports, and the reply is
  `{"statuses":[{"id":"…","status":"…", …}]}`. A report the server does not know
  yet is left out of the reply and asked about again later.
- A client asks in chunks of 50 open receipts. A 404 on the batch route means the
  server does not offer it. The client remembers that for the life of the client
  and goes on with one `GET /v1/reports/{id}/status` per receipt. A 404 on one of
  those is not a failure, because the server may not know the report yet.
- A batch reply the client cannot read (a 2xx or 4xx that is not a batch reply, a
  page that is not JSON, a reply without `statuses`) is treated as "the batch
  path did not work this time". The client asks one by one for the rest of that
  refresh, and does not remember it, because a sign-in page or a proxy may be
  answering for one refresh only. A 5xx or no answer counts as a failure, and two
  in a row stop the refresh. A 2xx reply that leaves out some of the ids leaves
  those receipts as they were.
- Only a receipt that is checking or live, and that has a `reportId`, is asked
  about.
- A refresh stops after two failures in a row, as soon as the device is offline,
  and when the 480 second pass budget has run out. The log says which.
- `ReceiptStatus` has a new value, `closed`, for a report that was looked at and
  closed without a change. `ReceiptState.closed` is terminal, shows its own
  wording (`receipt.closed`) and is not asked about again. The issue address stays
  on the receipt.
- A status the client does not recognise, and `unknown`, keep the state the
  receipt already had instead of resetting it to checking.
- The classification of a failed status request is explicit: 404 is not found, a
  5xx is a server error, and anything else is unrecognised.

## Consequences

- Refreshing 50 receipts is one request when the server offers the batch route,
  and the same number as before when it does not.
- A server written for 0.1.0 clients still works: it answers 404 to the batch
  route and the client falls back.
- A receipt is never moved backwards by a status the client cannot read.
- A server may add statuses later. A new one is read as unknown, so an older
  client keeps showing what it last knew.
