# 21. Attachments have byte limits, applied when they are saved

- Status: Accepted
- Date: 2026-12-08

## Context

The server limits a request body (`limits.requestMaxBytes`) and the size it
unpacks to (`limits.decompressedMaxBytes`). A screenshot or a diagnostics log
over what the server will take would be sent, refused, and retried for ever or
dropped after a refusal. An attachment is optional, so the note should not be
lost, nor should the person's time be spent, because an attachment is too big.

## Decision

- A screenshot is limited to 2,097,152 decoded bytes (`limits.screenshotMaxBytes`),
  measured from its base64 text without decoding it. Diagnostics are limited to
  65,536 bytes of their canonical JSON (`limits.diagnosticsMaxBytes`).
- `submit` checks this when it saves. An attachment over its limit is not saved.
  The note and the attachments that fit are saved.
- `SubmitResult.skipped` lists what was left out, each with its kind, the number
  of the screenshot where it applies and a reason: `tooLarge`, or `notSaved` when
  the attachment could not be written (ADR 18). The app should tell the person.
- A limit applies to the largest attachment that fits: a screenshot of exactly
  the limit is kept, and one byte over is left out.

## Consequences

- An attachment that the server would refuse is never queued.
- The person is told when something was left out, so a missing screenshot is not
  a surprise.
- The limits are in the contract, so every client applies the same ones.
