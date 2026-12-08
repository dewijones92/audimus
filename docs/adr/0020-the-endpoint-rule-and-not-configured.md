# 20. The endpoint rule, and what a client does with no usable endpoint

- Status: Accepted
- Date: 2026-12-08

## Context

The endpoint was only a prefix. An empty string, a typing mistake or a plain
`http` address to a real host all produced requests that failed in odd ways, and
each failure counted as an attempt and a backoff on a note that had done nothing
wrong. A report holds a person's words and an optional email address, which must
not cross a network in clear text.

## Decision

- `endpointStatusOf` gives one of four answers. `ready`: `https://` with a host,
  or `http://` with the host `localhost` or `127.0.0.1` (`endpoint` in the
  contract), the second for development. `notConfigured`: empty or only spaces.
  `insecure`: `http://` to any other host. `invalid`: anything else. Spaces
  around the endpoint are trimmed before the rule is applied and before it is
  used.
- After the scheme comes a host, an optional port from 1 to 65535 and an
  optional path with no space or control character. A query string or a fragment
  makes the endpoint `invalid`, because the client adds its own paths and a `?`
  or `#` would swallow them (`endpoint.remainderPattern`, `endpoint.portMin` and
  `endpoint.portMax` in the contract). This is stricter than the rule for a
  support link, which may carry a query.
- `AudimusConfig.endpointStatus` and `AudimusClient.endpointStatus` give the
  answer, so an app can say so in its settings.
- When the answer is not `ready`, `drain` stops at once with
  `DrainStop.notConfigured`. It sends nothing and counts no attempt or backoff,
  and the notes stay saved. `refreshReceipts` makes no request, and
  `afterSubmit` says the note is saved on the device and that sending is not set
  up in this build (`sheetSavedNotConfigured`), not that it will send when there
  is signal.
- This is a breaking change for an app that used a plain `http` address to a real
  host, or an Android emulator address such as `10.0.2.2`. It should use `https`,
  or `127.0.0.1` with a port forward.

## Consequences

- A mistake in the endpoint is visible and costs nothing, and the notes are sent
  once it is fixed.
- A report cannot be sent over clear text to a remote host by accident.
- The dev server (ADR 16) works over `http://127.0.0.1`.
