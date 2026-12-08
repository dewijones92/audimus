# 18. Canonical JSON writes numbers one way in every client

- Status: Accepted
- Date: 2026-12-08

## Context

The body of an entry is written once, in canonical form, and every retry sends
the same bytes (ADR 4). The 0.1.0 writer accepted only whole numbers: a double in
diagnostics, such as a battery level of 0.82, was dropped or made `submit` throw
something other than `SaveFailedException`, and a map that was not
`Map<String, Object?>` was refused. A second client could also write the same
double differently, which would make its bytes differ.

## Decision

- Canonical JSON has one rule for numbers, the one JavaScript's number-to-string
  conversion and RFC 8785 use. Take the shortest digits that read back as the same
  double, and let `point` be the position of the decimal point relative to those
  digits. A whole number written as `100.0` is `100`, and negative zero is `0`.
  - If the digits end before the point and the point is at most 21, write the
    digits and pad with zeros.
  - If the point is above 0 and at most 21, write a plain decimal.
  - If the point is above -6 and at most 0, write `0.` then zeros and the digits.
  - Otherwise write an exponent form, such as `1e+21`, `1e-7` or `2.5e-7`.
- NaN and the infinities cannot be written and are rejected. An integer beyond
  ±9007199254740991 is rejected, because other clients cannot hold it exactly.
- A whole double beyond that range, such as 2^60 or `1e21`, is not an integer
  and follows the rules above: `1152921504606847000`, `1e+21`. On the Dart VM
  the two are different types. On JavaScript (dart2js) every number is a double,
  so a whole number beyond the safe range cannot be told from a whole double and
  is written by the double rules, not rejected. The vectors therefore pin the
  double cases, and the integer rejections are skipped on that platform.
- A map or list that contains itself is rejected with an `ArgumentError`, like
  any other value that cannot be written, and does not overflow the stack.
- A map key must be a string. Any map is accepted, not only
  `Map<String, Object?>`. Keys are sorted by code point.
- A value that cannot be written makes `submit` throw `SaveFailedException`, and
  never any other exception, so the app has one failure to handle. The cause is
  kept on the exception. For an attachment it means that attachment is not saved
  and is reported in `SubmitResult.skipped`, and the note is still saved.
- The constants (largest safe integer, 21, -6) are in `canonicalJson` in the
  contract. `contract/conformance/vectors/numbers.json` pins 26 numbers and the
  five rejections, and the Python reference in `tools/gen/reference.py` agrees
  with the Dart writer on all of them.

## Consequences

- Diagnostics can carry ordinary measurements.
- Two clients that write the same body write the same bytes.
- A body written by 0.1.0 stays valid, because every number 0.1.0 could write is
  written the same way now.
