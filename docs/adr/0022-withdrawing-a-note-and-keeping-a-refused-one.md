# 22. Withdrawing a waiting note, and keeping a refused one

- Status: Accepted
- Date: 2026-12-08

## Context

A person who has pressed Send, and then thinks better of it while the device is
offline, had no way to take the note back. A note the server refused for good was
shown as "refused" with nothing to say what it had been or why.

## Decision

- `withdraw(key)` removes a note that is still waiting in the outbox, with its
  attachments and its receipt, and returns true. It returns false when the note
  is not waiting: the server already has it, the key is unknown, or it is being
  sent right now. The outbox claims an entry for the length of a send, and a
  claimed entry cannot be withdrawn, so a withdrawal cannot race a send.
- A withdrawal removes the attachments first and the note last, in one step that
  the outbox serialises with the other writes. A pass that listed the outbox
  before the withdrawal and reaches an attachment after it finds its note gone
  with no receipt, reads that as a withdrawal, and drops the attachment instead
  of sending it on its own. The rule has one exception: a note this pass
  delivered also leaves no waiting entry, and its receipt can be dismissed or
  pruned past the newest 200 while the pass runs, so the pass keeps the set of
  notes it delivered and never drops their attachments. An attachment whose note
  was not in the pass's list is sent.
- The children are removed first by design, so a failure part-way through a
  withdrawal can leave the note waiting without its attachments. The note is
  then sent alone, and nothing is sent for the attachments that were removed.
- A receipt whose note was refused keeps `note`, the person's words, and
  `refusal`, the server's reason cut to 500 characters
  (`refusal.storedReasonMaxLength`). The app can show both, and the person can
  copy their words out. `dismissReceipt` removes it from the list.
- The reason is the server's own text, and the receipt is stored on the person's
  device only.
- `afterSubmit(submitted, drained)` returns the message to show after sending
  (`sheetThanks`, `sheetSaved`, `sheetSavedOffline`, or `sheetSavedNotConfigured`
  when sending is not set up, ADR 20) and the receipt line for the note, so every
  app chooses the wording the same way.

## Consequences

- A change of mind costs nothing while a note is waiting.
- A refused note is not lost to the person who wrote it.
- A refused receipt holds a copy of the note until it is dismissed, or until it
  falls outside the newest 200 receipts.
