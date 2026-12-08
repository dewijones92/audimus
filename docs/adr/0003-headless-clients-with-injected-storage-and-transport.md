# 3. Headless clients with injected storage and transport

- Status: Accepted
- Date: 2026-12-04

## Context

A client that talks to the file system and the network directly is hard to test
and ties itself to one platform. The behaviour that matters (what to keep, what
to send, when to stop) is the same everywhere.

## Decision

- The Dart client is pure Dart with no `dart:io` in its core.
- The app passes in an `AudimusStore` (a small key and value store) and a
  `SendFunction` (one request in, one response out). Gzip is an optional injected
  encoder, along with the clock, the random source and the log. The encoder may
  finish later (it returns a value or a future), so an app can compress off the
  main isolate. If it throws, the request goes out uncompressed and the log says
  so.
- The client exposes a `changes` stream that fires when the outbox or the
  receipts change, so a screen can refresh without polling, and `dispose()`
  closes it.
- The client owns the behaviour: the outbox, the drain loop, receipts, the sheet
  state, the crash flow and the issue text. The app owns only how bytes reach a
  disk and a server.
- Clients in other languages are to follow the same shape and prove it with the
  shared conformance kit (ADR 11). Only the Dart client exists today, and CI runs
  it against the kit.
- This was proposed in the master plan.

## Consequences

- The whole client, including the failure paths, is tested with in-memory fakes.
- An app can run the client against any storage and any HTTP stack.
- The app must supply a transport that maps "no connection" to
  `OfflineException`, because the client treats that case differently from a
  timeout.
