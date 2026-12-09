import 'dart:math';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/install_id.dart'
    show installIdLength, installIdStorageKey;
import 'package:flutter_test/flutter_test.dart';

import 'support/test_world.dart';

class _BrokenStore extends FailableStore {
  _BrokenStore() : super(MemoryStore());

  bool failReads = false;

  @override
  Future<String?> read(String key) async {
    if (failReads) {
      throw StateError('unreadable');
    }
    return super.read(key);
  }
}

void main() {
  test('makes sixteen lowercase hex characters', () async {
    final id = await audimusInstallId(MemoryStore());

    expect(id, matches(RegExp(r'^[0-9a-f]{16}$')));
  });

  test('keeps the same id for the same store', () async {
    final store = MemoryStore();

    final first = await audimusInstallId(store);
    final second = await audimusInstallId(store);

    expect(second, first);
  });

  test('different stores get different ids', () async {
    final first = await audimusInstallId(MemoryStore());
    final second = await audimusInstallId(MemoryStore());

    expect(second, isNot(first));
  });

  test('a seeded random gives a repeatable id', () async {
    final first = await audimusInstallId(MemoryStore(), random: Random(7));
    final second = await audimusInstallId(MemoryStore(), random: Random(7));

    expect(second, first);
  });

  test('stores it under its own key', () async {
    final store = MemoryStore();
    final id = await audimusInstallId(store);

    expect(store.snapshot, {installIdStorageKey: id});
    expect(installIdStorageKey, startsWith('audimus.flutter.'));
  });

  test('an empty stored value is replaced', () async {
    final store = MemoryStore();
    await store.write(installIdStorageKey, '');

    final id = await audimusInstallId(store);

    expect(id, isNotEmpty);
    expect(await store.read(installIdStorageKey), id);
  });

  test('still returns an id when the store cannot save, and logs it', () async {
    final store = FailableStore(MemoryStore())..failWrites = true;
    final log = LogBuffer();

    final id = await audimusInstallId(store, log: log);

    expect(id, hasLength(installIdLength));
    expect(log.lines().single, contains('install id not saved'));
  });

  test('still returns an id when the store cannot read, and logs it', () async {
    final store = _BrokenStore()..failReads = true;
    final log = LogBuffer();

    final id = await audimusInstallId(store, log: log);

    expect(id, hasLength(installIdLength));
    expect(log.lines().first, contains('install id not read'));
  });
}
