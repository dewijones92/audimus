# 12. One support link rule and one set of wording

- Status: Accepted
- Date: 2026-12-04

## Context

Several apps want the same "support us" button. If each app words it and
validates its link on its own, the button reads differently from app to app, and
a typo or a hostile build value can open the wrong thing. Which page the button
opens is not the kit's business: it is an app's build-time choice.

## Decision

- The wording is two contract leaves, both taking `{app}` and so following the
  same display-name rule as the sheet title: `strings.support.label` (an emoji,
  one space, then "Support {app}") and `tips.support.opensInBrowser`, the
  accessible description, which says the link opens in the browser.
- The link rule is written once, as `supportLink` in `protocol.v1.json`: a
  required prefix and a pattern for the rest. After trimming ASCII whitespace, a
  value is usable only if it starts with `https://` in any case, then a host of
  letters, digits, dots and hyphens that starts with a letter or digit, an
  optional port of one to five digits, and an optional path, query or fragment
  that holds no whitespace or control character.
- Anything else means no button: an empty or missing value, plain `http`, a
  script or intent link, a bare host, a missing host, credentials in the link
  (an `@` before the path), a bad port, an address in brackets, or whitespace
  inside. Rejection is silent and total. There is no fallback link in the kit or
  in any app.
- The rule is implemented in the Python reference and as `usableSupportUrl` in
  the Dart client, which returns a `Uri` or null. `vectors/support_link.json`
  pins it, and the wording is pinned by the app name vectors.
- The rule judges the text, so every language agrees. It is deliberately
  stricter than a general URL parser: internationalised hosts must be given in
  their ASCII form.
- The same rule gates the issue link a receipt carries. `Receipt.issueUrl` is
  checked with `usableSupportUrl` both when a receipt is read from storage and
  when a status reply is merged into it. A link that fails is dropped, and a bad
  link in a reply never replaces a good one the receipt already holds. The name
  of the rule is historical: it is the kit's one rule for a link that an app may
  hand to the operating system.
- Proposed in the master plan. The receipt check was proposed in a review of
  the receipts code.

## Consequences

- An app shows the button only when its own build value is usable, and takes the
  label and description from the kit.
- A server, or a store that has been tampered with, cannot make an app open a
  `javascript:`, `file:`, `intent:` or plain `http:` link through a receipt. An
  app can open `Receipt.issueUrl` without checking it again.
- A receipt's link is stored as the parsed address, so surrounding whitespace is
  trimmed.
- Changing the wording changes every app on the next update. Changing the rule
  starts with a vector.
- The TypeScript and Kotlin clients must add the same helper before they are
  used, and must apply it to a receipt's issue link in the same two places.
