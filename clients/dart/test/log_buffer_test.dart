import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

void main() {
  test('lines carry a UTC time stamp and the message', () {
    final clock = FakeClock(DateTime.utc(2026, 12, 4, 10, 5, 9));
    final log = LogBuffer(clock.call);
    log.add('hello');
    expect(log.lines(), ['2026-12-04T10:05:09Z hello']);
  });

  test('a repeat inside the merge window is counted, not added', () {
    final clock = FakeClock();
    final log = LogBuffer(clock.call);
    log.add('same');
    clock.advance(const Duration(seconds: 5));
    log.add('same');
    log.add('same');
    expect(log.length, 1);
    expect(log.lines().single, endsWith('same (×3)'));
    expect(log.lines().single, startsWith('2026-12-04T10:00:05Z'));
  });

  test('a repeat that is further back than the window is added again', () {
    final log = LogBuffer(FakeClock().call);
    log.add('target');
    for (var index = 0; index < Protocol.logMergeWindow; index++) {
      log.add('other $index');
    }
    log.add('target');
    expect(log.length, Protocol.logMergeWindow + 2);
  });

  test('a repeat exactly at the edge of the window is still merged', () {
    final log = LogBuffer(FakeClock().call);
    log.add('target');
    for (var index = 0; index < Protocol.logMergeWindow - 1; index++) {
      log.add('other $index');
    }
    log.add('target');
    expect(log.length, Protocol.logMergeWindow);
  });

  test('keeps only the newest lines up to the capacity', () {
    final log = LogBuffer(FakeClock().call);
    for (var index = 0; index < Protocol.logCapacity + 50; index++) {
      log.add('line $index');
    }
    expect(log.length, Protocol.logCapacity);
    expect(log.lines().first, endsWith('line 50'));
    expect(log.lines().last, endsWith('line ${Protocol.logCapacity + 49}'));
  });

  test('cuts a long message and ends it with an ellipsis', () {
    final log = LogBuffer(FakeClock().call);
    log.add('x' * 1000);
    final message = log.lines().single.split(' ').last;
    expect(message.length, Protocol.logMaxLineLength);
    expect(message, endsWith('…'));
  });

  test('keeps a message of exactly the limit whole', () {
    final log = LogBuffer(FakeClock().call);
    log.add('x' * Protocol.logMaxLineLength);
    expect(log.lines().single, endsWith('x' * Protocol.logMaxLineLength));
  });

  test('flattens line breaks so one entry stays one line', () {
    final log = LogBuffer(FakeClock().call);
    log.add('a\nb\t c');
    expect(log.lines().single, endsWith('a b c'));
    expect(log.lines().single.contains('\n'), isFalse);
  });
}
