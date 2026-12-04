import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

final class _FailingStore implements AudimusStore {
  _FailingStore(this._inner);

  final MemoryStore _inner;
  bool failAllWrites = false;
  String? failWritesContaining;

  @override
  Future<String?> read(String key) => _inner.read(key);

  @override
  Future<void> write(String key, String value) {
    if (failAllWrites ||
        (failWritesContaining != null && key.contains(failWritesContaining!))) {
      throw const FileSystemFullException();
    }
    return _inner.write(key, value);
  }

  @override
  Future<void> delete(String key) => _inner.delete(key);

  @override
  Future<List<String>> keysWithPrefix(String prefix) =>
      _inner.keysWithPrefix(prefix);
}

final class FileSystemFullException implements Exception {
  const FileSystemFullException();
}

void main() {
  late MemoryStore inner;
  late _FailingStore store;
  late AudimusClient client;

  setUp(() {
    inner = MemoryStore();
    store = _FailingStore(inner);
    client = AudimusClient(
      config: testConfig(),
      store: store,
      send: FakeServer().handle,
      clock: FakeClock().call,
    );
  });

  Future<SheetState> sheetWithNote() async =>
      (await client.openSheet()).withNote('It crashes when I rotate');

  test(
    'a failed note save throws the shared wording and keeps nothing',
    () async {
      store.failAllWrites = true;
      final state = await sheetWithNote();

      await expectLater(
        client.submit(state),
        throwsA(
          isA<SaveFailedException>()
              .having(
                (error) => error.message,
                'message',
                const AudimusStringsEn().sheetSaveFailed,
              )
              .having(
                (error) => error.cause,
                'cause',
                isA<FileSystemFullException>(),
              ),
        ),
      );
      expect(await client.waitingCount(), 0);
      expect(
        client.log.lines().any((line) => line.contains('save failed')),
        isTrue,
      );
    },
  );

  test(
    'a failed screenshot save keeps the note and drops the screenshot',
    () async {
      store.failWritesContaining = '.s1';
      final state = (await sheetWithNote()).withScreenshot(true);

      final result = await client.submit(
        state,
        screenshots: [testScreenshot(1)],
      );

      expect(result.attachmentKeys, isEmpty);
      expect(await client.waitingCount(), 1);
    },
  );

  test(
    'a failed automatic crash save returns null instead of throwing',
    () async {
      await client.setCrashChoice(CrashChoice.always);
      store.failAllWrites = true;

      final key = await client.sendCrashAutomatically(
        const CrashInfo(errorType: 'StateError'),
      );

      expect(key, isNull);
    },
  );
}
