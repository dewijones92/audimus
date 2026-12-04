# 5. Only a JSON refusal from our own server is final

- Status: Accepted
- Date: 2026-12-04

## Context

Between a phone and the server sit proxies, captive portals, sign-in pages and
gateways, all of which can answer with a 4xx or a 200 that says nothing about
whether the note was kept. Treating any of those as final loses notes.

## Decision

- A response is Accepted only when it is 2xx and its JSON body has a non-empty
  string `id`.
- A response is Refused only when it is a 4xx other than 404, 408, 425 and 429,
  and its body is JSON with a string `refused` field. Anything else is not final.
- 3xx is a redirect, 5xx is a server error, 404 means not yet found, and 408,
  425 and 429 mean rate limited. A 2xx without an id, a 4xx without a JSON
  refusal and any other reply are unrecognised. All of them keep the note and
  retry.
- An exception that means no connection is offline. A timeout or any other
  exception is no answer, and is logged by its type.
- This was proposed in the master plan.

## Consequences

- A sign-in page that answers 200, a 404 during a deploy and a 413 from a proxy
  all keep the note.
- The server must send `{"refused": "<reason>"}` to refuse a note for good.
- The vectors in `contract/conformance/vectors/classification.json` and the
  scenarios for each case pin this down. CI runs the Dart client against them;
  other clients are to do the same when they are built.
