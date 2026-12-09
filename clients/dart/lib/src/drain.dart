import 'dart:convert';

import 'clock.dart';
import 'crash_consent.dart';
import 'endpoint.dart';
import 'generated/protocol.g.dart';
import 'log_buffer.dart';
import 'outbox.dart';
import 'receipts.dart';
import 'text.dart';
import 'transport.dart';

enum DrainTrigger { launch, tap, background, networkRestored, afterSend }

enum DrainStop {
  finished,
  offline,
  noSignal,
  budget,
  alreadyRunning,
  notConfigured,
}

final class DrainResult {
  const DrainResult({
    required this.stop,
    required this.accepted,
    required this.refused,
    required this.retryLater,
    required this.remaining,
  });

  final DrainStop stop;
  final int accepted;
  final int refused;
  final int retryLater;
  final int remaining;
}

final class Drainer {
  Drainer({
    required Outbox outbox,
    required Transport transport,
    required ReceiptBook receipts,
    required CrashConsent consent,
    required EndpointStatus Function() endpoint,
    required LogBuffer log,
    required Clock clock,
    void Function()? onChange,
  }) : _outbox = outbox,
       _transport = transport,
       _receipts = receipts,
       _consent = consent,
       _endpoint = endpoint,
       _log = log,
       _clock = clock,
       _onChange = onChange ?? _ignore;

  static void _ignore() {}

  final Outbox _outbox;
  final Transport _transport;
  final ReceiptBook _receipts;
  final CrashConsent _consent;
  final EndpointStatus Function() _endpoint;
  final LogBuffer _log;
  final Clock _clock;
  final void Function() _onChange;
  bool _running = false;
  DrainTrigger? _pending;

  Future<DrainResult> run(DrainTrigger trigger) async {
    if (_running) {
      _pending = trigger;
      _log.add(
        'drain ${trigger.name} remembered: another drain is running and '
        'will go round again',
      );
      return DrainResult(
        stop: DrainStop.alreadyRunning,
        accepted: 0,
        refused: 0,
        retryLater: 0,
        remaining: (await _outbox.all()).length,
      );
    }
    _running = true;
    try {
      var result = await _pass(trigger);
      var next = _pending;
      while (next != null && result.stop == DrainStop.finished) {
        _pending = null;
        final again = await _pass(next);
        result = DrainResult(
          stop: again.stop,
          accepted: result.accepted + again.accepted,
          refused: result.refused + again.refused,
          retryLater: result.retryLater + again.retryLater,
          remaining: again.remaining,
        );
        next = _pending;
      }
      return result;
    } finally {
      _pending = null;
      _running = false;
    }
  }

  Future<DrainResult> _pass(DrainTrigger trigger) async {
    final endpoint = _endpoint();
    if (endpoint != EndpointStatus.ready) {
      final remaining = (await _outbox.all()).length;
      _log.add(
        'drain ${trigger.name} not run: the endpoint is ${endpoint.name} '
        'remaining=$remaining',
      );
      return DrainResult(
        stop: DrainStop.notConfigured,
        accepted: 0,
        refused: 0,
        retryLater: 0,
        remaining: remaining,
      );
    }
    final started = _clock();
    final snapshot = Outbox.drainOrder(
      await _outbox.all(),
      nowMs: started.millisecondsSinceEpoch,
    );
    final inSnapshot = <String>{for (final entry in snapshot) entry.key};
    final present = <String>{...inSnapshot};
    final deliveredThisPass = <String>{};
    var accepted = 0;
    var refused = 0;
    var retryLater = 0;
    var consecutiveFailures = 0;
    var stop = DrainStop.finished;

    for (final entry in snapshot) {
      if (!present.contains(entry.key)) {
        continue;
      }
      final parent = entry.parentKey;
      if (!entry.isNote && parent != null) {
        if (present.contains(parent)) {
          continue;
        }
        final parentReceipt = await _receipts.find(parent);
        if (parentReceipt != null &&
            parentReceipt.state == ReceiptState.refused) {
          await _outbox.remove(entry.key);
          present.remove(entry.key);
          _log.add('dropped ${entry.key}: its report was refused');
          _onChange();
          continue;
        }
        if (parentReceipt == null &&
            inSnapshot.contains(parent) &&
            !deliveredThisPass.contains(parent)) {
          await _outbox.removeUnclaimed(entry.key);
          present.remove(entry.key);
          _log.add(
            'dropped ${entry.key}: its report was withdrawn and has no '
            'receipt',
          );
          _onChange();
          continue;
        }
      }
      final now = _clock();
      if (trigger == DrainTrigger.background &&
          entry.isWaitingOut(now.millisecondsSinceEpoch)) {
        continue;
      }
      if (now.difference(started).inSeconds >=
          Protocol.retryPassBudgetSeconds) {
        _log.add('drain ${trigger.name} stopped: out of time for this pass');
        stop = DrainStop.budget;
        break;
      }
      if (entry.automatic && !await _mayStillSendAutomatic(entry)) {
        present.remove(entry.key);
        continue;
      }

      final body = await _outbox.claim(entry.key);
      if (body == null) {
        present.remove(entry.key);
        if (await _outbox.exists(entry.key) &&
            await _outbox.readBody(entry.key) == null) {
          await _outbox.remove(entry.key);
          _log.add('dropped ${entry.key}: it has no body to send');
          _onChange();
        } else {
          _log.add('skipped ${entry.key}: it was withdrawn');
        }
        continue;
      }

      if (entry.automatic && !await _stillConsentedAfterClaim(entry)) {
        present.remove(entry.key);
        continue;
      }

      try {
        final outcome = await _transport.post(
          path: entry.path,
          body: body,
          idempotencyKey: entry.key,
        );
        switch (outcome) {
          case Accepted(:final reportId):
            if (entry.isNote) {
              deliveredThisPass.add(entry.key);
              await _receipts.upsert(
                Receipt(
                  key: entry.key,
                  state: ReceiptState.checking,
                  createdAtMs: entry.createdAtMs,
                  reportId: reportId,
                  title: entry.title,
                ),
              );
            }
            await _outbox.remove(entry.key);
            present.remove(entry.key);
            accepted++;
            consecutiveFailures = 0;
          case Refused(:final status, :final reason):
            _log.add('refused ${entry.key} with $status "$reason"');
            if (entry.isNote) {
              await _receipts.upsert(
                Receipt(
                  key: entry.key,
                  state: ReceiptState.refused,
                  createdAtMs: entry.createdAtMs,
                  title: entry.title,
                  note: _noteOf(body),
                  refusal: truncateCodePoints(
                    reason,
                    Protocol.refusalStoredReasonMaxLength,
                  ),
                ),
              );
              for (final child in snapshot) {
                if (child.parentKey == entry.key &&
                    present.contains(child.key)) {
                  await _outbox.remove(child.key);
                  present.remove(child.key);
                }
              }
            }
            await _outbox.remove(entry.key);
            present.remove(entry.key);
            refused++;
            consecutiveFailures = 0;
          case NotYet(reason: NotYetReason.offline):
            await _outbox.update(entry.afterOffline());
            retryLater++;
            stop = DrainStop.offline;
          case NotYet(:final reason, :final retryAfterSeconds):
            final attemptsAfter = entry.attempts + 1;
            var wait = backoffFor(attemptsAfter);
            if (retryAfterSeconds != null &&
                Duration(seconds: retryAfterSeconds) > wait) {
              wait = Duration(seconds: retryAfterSeconds);
            }
            await _outbox.update(
              entry.afterFailure(
                nextAttemptAtMs:
                    _clock().millisecondsSinceEpoch + wait.inMilliseconds,
                outcome: reason.name,
              ),
            );
            retryLater++;
            consecutiveFailures++;
            if (consecutiveFailures >=
                Protocol.retryStopAfterConsecutiveFailures) {
              stop = DrainStop.noSignal;
            }
        }
      } finally {
        _outbox.release(entry.key);
      }
      _onChange();
      if (stop != DrainStop.finished) {
        break;
      }
    }

    final remaining = (await _outbox.all()).length;
    _log.add(
      'drain ${trigger.name} ${stop.name}: accepted=$accepted '
      'refused=$refused retryLater=$retryLater remaining=$remaining',
    );
    return DrainResult(
      stop: stop,
      accepted: accepted,
      refused: refused,
      retryLater: retryLater,
      remaining: remaining,
    );
  }

  Future<bool> _mayStillSendAutomatic(OutboxEntry entry) async {
    final choice = await _readChoice(entry);
    if (choice == null) {
      return false;
    }
    if (choice == CrashChoice.always) {
      return true;
    }
    await _outbox.removeUnclaimed(entry.key);
    _log.add(
      'automatic report ${entry.key} dropped: crash choice is ${choice.name}',
    );
    _onChange();
    return false;
  }

  Future<bool> _stillConsentedAfterClaim(OutboxEntry entry) async {
    final choice = await _readChoice(entry);
    if (choice == CrashChoice.always) {
      return true;
    }
    _outbox.release(entry.key);
    if (choice != null) {
      await _outbox.removeUnclaimed(entry.key);
      _log.add(
        'automatic report ${entry.key} dropped after it was claimed: crash '
        'choice is now ${choice.name}',
      );
      _onChange();
    }
    return false;
  }

  Future<CrashChoice?> _readChoice(OutboxEntry entry) async {
    try {
      return await _consent.read();
    } on Object catch (error) {
      _log.add(
        'automatic report ${entry.key} held back: the crash choice could not '
        'be read (${error.runtimeType})',
      );
      return null;
    }
  }

  String? _noteOf(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, Object?>
          ? readString(decoded, 'note')
          : null;
    } on FormatException {
      return null;
    }
  }
}
