# Security policy

Audimus handles other people's words, so we take reports about it seriously.

## Reporting a problem

Please do not open a public issue for a security problem. Use GitHub's private
vulnerability reporting on this repository ("Security" tab, "Report a
vulnerability"). If that is not available, open an issue that says only that you
have a security concern and how to reach you, and leave out the details.

We will acknowledge a report within a week and tell you what we plan to do.

## What is in scope

- The contract: schema, wording, issue layout and conformance kit.
- The clients and the generator in this repository.
- Anything that could expose a person's private data (their email, diagnostics
  or screenshots) in a public issue, or let a stranger post to a repository they
  should not be able to reach.

## What is not

- An app that uses Audimus and the way it stores its own settings.
- A service you run yourself with your own configuration.

## Supported versions

Only the latest released version receives fixes. Within a contract version the
schema only grows, so updating is always safe.
