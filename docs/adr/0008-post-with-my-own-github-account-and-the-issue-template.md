# 8. "Post with my own GitHub account" and the issue template

- Status: Accepted
- Date: 2026-12-04

## Context

Some people would rather post under their own name. A pre-filled GitHub link lets
them, without the app handling a GitHub login.

## Decision

- Dewi decided on 2026-12-04 that the sheet offers a "Post with my own GitHub
  account" link. It opens the repository's new-issue page with the title and body
  filled in.
- The link is hidden when the note is empty or when the note is being kept
  private.
- The title is the first non-blank line of the note, cut to 80 code points with an
  ellipsis, with a fallback when there is none.
- The body is the note, a facts line (app, version, platform and the item if any)
  and, when known, a reference.
- The link never contains the email, diagnostics or screenshots. It is cut to
  7500 characters by trimming the note, using a binary search.
- The template (`contract/issue/issue.v1.json`) and the truncation rule were
  proposed in Phase A.

## Consequences

- The same text is used for the server-created issue and the pre-filled link, so
  they match.
- The app must supply the target repository in its configuration.
