import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/pending_crash_store.dart'
    show pendingCrashStackMaxLength, pendingCrashStorageKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MemoryStore store;
  late PendingCrashStore pending;

  setUp(() {
    store = MemoryStore();
    pending = PendingCrashStore(store);
  });

  test('reads nothing before anything is written', () async {
    expect(await pending.read(), isNull);
  });

  test('round-trips the error type and the stack', () async {
    await pending.write(
      const CrashInfo(errorType: 'StateError', stackTrace: '#0 a (a.dart:1)'),
    );

    final crash = await pending.read();
    expect(crash!.errorType, 'StateError');
    expect(crash.stackTrace, '#0 a (a.dart:1)');
  });

  test('round-trips a crash with no stack', () async {
    await pending.write(const CrashInfo(errorType: 'StateError'));

    final crash = await pending.read();
    expect(crash!.errorType, 'StateError');
    expect(crash.stackTrace, isNull);
  });

  test('clear removes it', () async {
    await pending.write(const CrashInfo(errorType: 'StateError'));
    await pending.clear();

    expect(await pending.read(), isNull);
  });

  test('a second write replaces the first', () async {
    await pending.write(const CrashInfo(errorType: 'First'));
    await pending.write(const CrashInfo(errorType: 'Second'));

    expect((await pending.read())!.errorType, 'Second');
  });

  test('a very long stack is cut to the limit by code points', () async {
    final long = '😀' * (pendingCrashStackMaxLength + 50);
    await pending.write(CrashInfo(errorType: 'E', stackTrace: long));

    final stack = (await pending.read())!.stackTrace!;
    expect(stack.runes.length, pendingCrashStackMaxLength);
  });

  test('uses its own key, apart from the kit keys', () async {
    await pending.write(const CrashInfo(errorType: 'E'));

    expect(store.snapshot.keys, [pendingCrashStorageKey]);
    expect(pendingCrashStorageKey, startsWith('audimus.flutter.'));
  });

  test('damaged JSON reads as nothing', () async {
    await store.write(pendingCrashStorageKey, '{not json');

    expect(await pending.read(), isNull);
  });

  test('JSON of the wrong shape reads as nothing', () async {
    await store.write(pendingCrashStorageKey, '[1,2]');
    expect(await pending.read(), isNull);

    await store.write(pendingCrashStorageKey, '{"errorType":7}');
    expect(await pending.read(), isNull);
  });

  test('a stack of the wrong type is dropped but the crash is kept', () async {
    await store.write(
      pendingCrashStorageKey,
      '{"errorType":"E","stackTrace":5}',
    );

    final crash = await pending.read();
    expect(crash!.errorType, 'E');
    expect(crash.stackTrace, isNull);
  });
}
