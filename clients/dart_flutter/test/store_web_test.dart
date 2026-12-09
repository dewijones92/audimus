@TestOn('browser')
library;

import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/store_web.dart' show IndexedDbAudimusStore;
import 'package:flutter_test/flutter_test.dart';

import 'support/store_contract.dart';

var _databases = 0;

String _freshName(String prefix) =>
    '$prefix-${_databases++}-${DateTime.now().microsecondsSinceEpoch}';

void main() {
  runStoreContract(
    'indexeddb',
    () async => IndexedDbAudimusStore(databaseName: _freshName('audimus-test')),
  );

  test('openAudimusStore opens a working store with no directory', () async {
    final store = await openAudimusStore(name: _freshName('audimus-open'));
    await store.write('key', 'value');
    expect(await store.read('key'), 'value');
  });
}
