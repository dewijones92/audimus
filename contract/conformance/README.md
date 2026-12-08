# Conformance kit

Every client, in every language, must agree with these files. They are the executable form of the contract.

- `vectors/` holds pure input and output pairs: canonical JSON, titles, keys, the issue body, the GitHub link, support links, the app name wording, response classification and the retry budget. The Python reference in `tools/gen/reference.py` checks them on every `generate.py --check`, so a vector that disagrees with the reference fails CI before any client sees it.
- `scenarios/` holds scripted conversations between a client and a fake server on a fake clock. They check behaviour that no single function owns: what stays in the outbox, in what order things are sent, and when a pass stops.

- `scenario.schema.json` is a JSON Schema for scenario files. Every object in it refuses keys it does not list, so a misspelt key is an error and never a silent no-op. `generate.py --check` validates every scenario against it, and the Dart runner reads its allowed keys from the same file.
- `must-fail/` holds cases that must be rejected, to prove the kit can fail. See below.

A client passes when every vector and every scenario holds. Adding a client means writing a small runner for each, not new expectations.

## Must-fail cases

- `must-fail/scenarios/` are valid in shape but claim something false. A runner must fail each one.
- `must-fail/malformed/` are invalid against `scenario.schema.json`. `generate.py --check` confirms the schema rejects each one, and a runner must fail each one too.
- `must-fail/vectors/` use the same layout as `vectors/`, with deliberately wrong expected values. `generate.py --check` confirms the Python reference rejects every case, and each client's tests must reject them as well.

A runner that passes any of these is broken.

## Vectors

Each file is a JSON object with a `cases` array (the budget file is described in its own keys). A case has the inputs and the exact expected output. Runners compare strings byte for byte.

## Scenarios

A scenario is `{ "name", "description", "steps": [...] }`. The runner gives the client:

- an in-memory store;
- a fake clock starting at a fixed instant, advanced only by `advance` steps and by the fake server's simulated wait;
- a fake server holding every report and attachment it accepted;
- an online or offline network.

Steps run in order. Each has an `op`.

| op | fields | meaning |
| --- | --- | --- |
| `submit` | `note`, optional `label`, `screenshots` (count), `diagnostics` (bool) | Save a report as the person pressing send would. Nothing is sent. `label` names the note in `requestOrder`. An attachment is named `<label>.s<N>` for the Nth screenshot and `<label>.d` for diagnostics. A note with no label is named `n<N>` in order of submission, starting at 1. |
| `advance` | `seconds` | Move the fake clock forward. |
| `network` | `online` | Switch the connection on or off. While off, the fake transport fails every send with an offline error before anything is put on the network. The client records it as an offline attempt, not a real one, and sets no backoff. |
| `server` | `script` | Replace the fake server's script. Each request consumes the next item. When the script is empty the server accepts. |
| `drain` | `trigger`, optional `repeat`, `expect` | Run one pass of the outbox. `repeat` runs it that many times. The result of the last pass is checked against `expect`. |
| `restart` | none | Throw away the client and build a new one on the same store and clock. |
| `expect` | see below | Check the state of the whole world. |

### Server script items

| item | meaning |
| --- | --- |
| `{ "acceptButLoseReply": true }` | Store the report, then behave as if the reply never arrived (a timeout). |
| `{ "respond": { "status", "headers", "body" } }` | Answer with exactly this. Anything that is not an accept is not stored. |
| `{ "throw": "offline" }` or `{ "throw": "timeout" }` | The transport fails before any answer. |

Any item may carry `"times": N` to be used N times in a row. An unscripted request is accepted with `202` and `{"id": "...", "duplicate": false}`, or `"duplicate": true` when that idempotency key is already stored.

### Triggers

`launch`, `tap`, `background`, `networkRestored`, `afterSend`. Only `background` respects each entry's next attempt time. The others try everything that is eligible.

### drain `expect`

All fields are optional.

| field | meaning |
| --- | --- |
| `stop` | Why the pass ended: `finished` (nothing eligible is left), `offline` (a send found the device offline, so the pass stops at once), `noSignal` (two failures in a row), `budget` (the pass ran out of time) or `alreadyRunning`. |
| `accepted` | Entries the server accepted in the pass. |
| `refused` | Entries the server finally refused in the pass. |
| `retryLater` | Entries that failed and stay saved. |
| `remaining` | Entries left in the outbox when the pass ended. |

### expect

All fields are optional.

| field | meaning |
| --- | --- |
| `outbox` | Entries currently saved on the device. |
| `serverReports` | Distinct reports stored by the server. |
| `serverAttachments` | Distinct attachments stored by the server. |
| `requests` | Requests the client put on the fake network, including ones scripted to fail or to lose their reply. None are counted while the network is off. |
| `requestOrder` | Labels of every request in the order they arrived. |
| `outboxAttempts` | Per entry of the given `kind`: its `attempts` and `offlineAttempts`. |
| `receipts` | The receipt state of each submitted note, in the order submitted: `waiting`, `checking`, `live`, `shipped` or `refused`. |

## Adding a scenario

Write a name that states the behaviour, a description that says why it matters to a person, and as few steps as prove it. Run the Python reference first if a vector is involved, then every client runner.
