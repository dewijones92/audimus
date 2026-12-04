# 1. A public, app-agnostic kit under Apache-2.0

- Status: Accepted
- Date: 2026-12-04

## Context

Several apps need the same thing: a friendly way for people to send feedback, and
a careful way to report crashes. Each solving it alone means the same bugs found
repeatedly and the same wording written repeatedly.

## Decision

- Audimus is its own repository, separate from every app that uses it.
- The repository is public. Dewi chose a public repository on 2026-12-04.
- The licence is Apache-2.0, which the master plan recommended and Dewi accepted
  on 2026-12-04 ("Yeah, all sounds good").
- The repository names no apps. Which app reports to which repository is
  configuration held outside it. This was proposed in the master plan. A lint
  (`tools/gen/lint.py`) fails on any forbidden term supplied through
  `AUDIMUS_FORBIDDEN_TERMS`, so the rule is checked rather than remembered.
- Examples and fixtures use `example-app` and `example-org`.

## Consequences

- A fix or an improvement reaches every app that updates the kit.
- Anyone can read how reports are handled, which suits a kit that handles other
  people's words.
- The forbidden terms list is a secret, because the list itself would name the
  apps. Without the secret the lint still runs but checks nothing in that part.
