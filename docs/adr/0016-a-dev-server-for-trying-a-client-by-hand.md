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
- It is for trying a client, not for running one. It has no authentication, no
  limits and no persistence, and it listens on the loopback address by default.
- Options make a client's retry and refusal paths easy to watch: a fixed receipt
  status, a number of leading 503s, and a refusal reason.

## Consequences

- A client developer can run a server in one command and see each request.
- It is not the production server and does not replace the conformance kit. It
  does not check the checks a real server makes, such as rate limits.
- It follows the contract through the generated models, so a contract change
  reaches it without an edit.
