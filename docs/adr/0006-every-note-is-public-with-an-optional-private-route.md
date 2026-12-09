# 6. Every note is public, with a keep-private option on trusted devices

- Status: Accepted
- Date: 2026-12-04

## Context

Public issues let people see each other's ideas and follow progress, which is
the point of a community-minded kit. Some notes still should not be public.

## Decision

- Dewi decided on 2026-12-04 that every note is public, with no private route
  for ordinary users. The sheet says so in plain words before anyone sends.
- A "Keep this one private" tick exists only on a trusted device. It is visible
  and ticked by default only when the app's configuration says the device is
  trusted. Dewi accepted this on 2026-12-04 ("Yeah, all sounds good").
- The email is optional, validated, and never put in the public issue.
  Diagnostics and screenshots are private and never put in the public issue.

- Reports that are never public (updated 2026-12-08): an automatic report, a
  report of kind `crash`, and any report with `keepPrivate` true. A crash sheet
  therefore shows no public notice, no GitHub link and no keep-private tick,
  because its report is private whatever the person does. The client sets
  `keepPrivate` true on every automatic report.
- `keepPrivate` fails closed. The contract says a server never posts a report
  with `keepPrivate` true. A server that does not trust the device holds the
  report instead of ignoring the request, so a request to keep something off
  GitHub is never turned into a public post.
- The GitHub link ("post with my own account", ADR 8) names the item by the same
  capped title the report carries, so a long title cannot make the link too long.

## Consequences

- The wording is honest: what the sheet says is what happens.
- `trustedDevice` is only a hint to the interface. Whether a note may stay off
  GitHub must be decided by the server, which can check who is asking. The
  client cannot enforce it. The dev server (ADR 16) never gives a private report
  an issue link in any status: when it is told `live` or `shipped` it answers
  held, and `closed` stays closed.
