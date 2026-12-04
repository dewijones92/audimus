import 'clock.dart';
import 'generated/protocol.g.dart';
import 'log_buffer.dart';
import 'outbox.dart';
import 'receipts.dart';
import 'transport.dart';

enum DrainTrigger { launch, tap, background, networkRestored, afterSend }

enum DrainStop { finished, offline, noSignal, budget, alreadyRunning }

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
    required LogBuffer log,
    required Clock clock,
  }) : _outbox = outbox,
       _transport = transport,
       _receipts = receipts,
       _log = log,
       _clock = clock;

  final Outbox _outbox;
  final Transport _transport;
  final ReceiptBook _receipts;
  final LogBuffer _log;
  final Clock _clock;
  bool _running = false;

  Future<DrainResult> run(DrainTrigger trigger) async {
    if (_running) {
      _log.add('drain ${trigger.name} skipped: another drain is running');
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
      return await _pass(trigger);
    } finally {
      _running = false;
    }
  }

  Future<DrainResult> _pass(DrainTrigger trigger) async {
    final started = _clock();
    final snapshot = await _outbox.all();
    final present = <String>{for (final entry in snapshot) entry.key};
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
          continue;
        }
      }
      final now = _clock();
      if (trigger == DrainTrigger.background &&
          entry.nextAttemptAtMs > now.millisecondsSinceEpoch) {
        continue;
      }
      if (now.difference(started).inSeconds >=
          Protocol.retryPassBudgetSeconds) {
        _log.add('drain ${trigger.name} stopped: out of time for this pass');
        stop = DrainStop.budget;
        break;
      }

      final outcome = await _transport.post(
        path: entry.path,
        body: entry.body,
        idempotencyKey: entry.key,
      );

      switch (outcome) {
        case Accepted(:final reportId):
          if (entry.isNote) {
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
              ),
            );
            for (final child in snapshot) {
              if (child.parentKey == entry.key && present.contains(child.key)) {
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
          await _outbox.put(entry.afterOffline());
          retryLater++;
          stop = DrainStop.offline;
        case NotYet(:final reason, :final retryAfterSeconds):
          final attemptsAfter = entry.attempts + 1;
          var wait = backoffFor(attemptsAfter);
          if (retryAfterSeconds != null &&
              Duration(seconds: retryAfterSeconds) > wait) {
            wait = Duration(seconds: retryAfterSeconds);
          }
          await _outbox.put(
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
}
