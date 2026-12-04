# 6. Every note is public, with a keep-on-my-Pi option on trusted devices

- Status: Accepted
- Date: 2026-12-04

## Context

Public issues let people see each other's ideas and follow progress, which is
the point of a community-minded kit. Some notes still should not be public.

## Decision

- Dewi decided on 2026-12-04 that every note is public, with no private route
  for ordinary users. The sheet says so in plain words before anyone sends.
- A "Keep this one on my Pi" tick exists only on a trusted device. It is visible
  and ticked by default only when the app's configuration says the device is
  trusted. Dewi accepted this on 2026-12-04 ("Yeah, all sounds good").
- The email is optional, validated, and never put in the public issue.
  Diagnostics and screenshots are private and never put in the public issue.

## Consequences

- The wording is honest: what the sheet says is what happens.
- `trustedDevice` is only a hint to the interface. Whether a note may stay off
  GitHub must be decided by the server, which can check who is asking. The
  client cannot enforce it.
