# 10. Wording rules: emoji first, plain tips, UK spelling

- Status: Accepted
- Date: 2026-12-04

## Context

The wording is shared by every app, so it has to be consistent, friendly and
checkable.

## Decision

- Wording lives in `contract/strings/sheet.<code>.json` and is generated into
  every client.
- Every `strings` leaf starts with an emoji. Every `tips` leaf is plain text with
  none.
- Spelling is UK English. Placeholders are declared once, and every translation
  must use the same set as the English text.
- `tools/gen/lint.py` enforces all of this, plus no stray braces and no doubled
  or trailing spaces.
- Proposed in Phase A.

## Consequences

- A new language is a new file with the same keys. The lint refuses it if keys or
  placeholders differ.
- Changing wording changes every app on the next update.
