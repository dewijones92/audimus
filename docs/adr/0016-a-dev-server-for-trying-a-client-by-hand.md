# 16. A dev server for trying a client by hand

- Status: Accepted
- Date: 2026-12-08

## Context

Trying a client against a server meant writing a throwaway server first. The
protocol is small, and the generated Python models and constants already describe
it.

## Decision

- `tools/dev_server/dev_server.py` is a server for the client-facing protocol that
  uses only the Python standard library. It accepts reports and attachments,
  answers receipt status requests, and prints what it receives.
- It is built on the generated Python in `server/app/generated`, so it speaks the
  contract and not a copy of it.
- It keeps what it stores in memory, and writes each body to a folder only when
  asked.
- It is for trying a client, not for running one. It has no authentication and no
  persistence, it has no limits beyond the protocol's, and it listens on the
  loopback address by default.
- It enforces the protocol's size limits, because a client's handling of a
  refusal is part of what is being tried. A body over `limits.requestMaxBytes`
  is refused with a JSON 413 refusal, and so is a gzip body that unpacks to more
  than `limits.decompressedMaxBytes`. A chunked body is answered 411, a negative
  or unreadable `Content-Length` and JSON nested too deeply are answered 400, and
  none of those three carries a `refused` field, so a client treats them as
  trouble to retry and not as a final no (ADR 5).
- It answers the batch status route, and `--no-batch` turns that route into a
  404 so a client's fallback to one request a report can be watched (ADR 19).
- It never publishes what a real server never publishes (ADR 6): an automatic
  report, a report of kind `crash` and a report that asks to be kept private are
  held, whatever `--status` says: `live` and `shipped` answer held for it, and
  `closed` stays closed. It is never given an issue URL or number, in any status.
- A report is recorded only after its body has been written, when `--save-to` is
  given. If the write fails the server answers 500 and has recorded nothing, so
  the client's retry is stored and not mistaken for a duplicate.
- Options make a client's retry and refusal paths easy to watch: a fixed receipt
  status, a number of leading 503s, a refusal reason and no batch route.

## Consequences

- A client developer can run a server in one command and see each request.
- It is not the production server and does not replace the conformance kit. It
  does not check the checks a real server makes, such as rate limits.
- It lives in the GitHub repository and is not part of the published package.
- It follows the contract through the generated models, so a contract change
  reaches it without an edit.
