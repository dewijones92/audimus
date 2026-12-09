import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:audimus/audimus.dart';

import 'store_location.dart';

const String _objectStoreName = 'entries';
const int _databaseVersion = 1;
const String _readOnly = 'readonly';
const String _readWrite = 'readwrite';

@JS('indexedDB')
external JSObject? get _rawFactory;

extension type _Factory._(JSObject _) implements JSObject {
  external _OpenRequest open(String name, int version);
}

extension type _Request._(JSObject _) implements JSObject {
  external JSAny? get result;
  external JSObject? get error;
  external set onsuccess(JSFunction? handler);
  external set onerror(JSFunction? handler);
}

extension type _OpenRequest._(JSObject _) implements _Request {
  external set onupgradeneeded(JSFunction? handler);
  external set onblocked(JSFunction? handler);
}

extension type _Database._(JSObject _) implements JSObject {
  external _Transaction transaction(String storeName, String mode);
  external _Store createObjectStore(String name);
}

extension type _Transaction._(JSObject _) implements JSObject {
  external _Store objectStore(String name);
  external JSObject? get error;
  external set oncomplete(JSFunction? handler);
  external set onerror(JSFunction? handler);
  external set onabort(JSFunction? handler);
}

extension type _Store._(JSObject _) implements JSObject {
  @JS('get')
  external _Request getValue(String key);
  external _Request put(String value, String key);
  @JS('delete')
  external _Request deleteValue(String key);
  external _Request getAllKeys();
}

String _describe(JSObject? error) {
  if (error == null) {
    return 'unknown error';
  }
  final name = error.getProperty<JSString?>('name'.toJS)?.toDart;
  final message = error.getProperty<JSString?>('message'.toJS)?.toDart;
  return '${name ?? 'error'}: ${message ?? ''}';
}

Future<JSAny?> _resultOf(_Request request) {
  final done = Completer<JSAny?>();
  request.onsuccess =
      (() {
        if (!done.isCompleted) {
          done.complete(request.result);
        }
      }).toJS;
  request.onerror =
      (() {
        if (!done.isCompleted) {
          done.completeError(
            StateError('IndexedDB request failed: ${_describe(request.error)}'),
          );
        }
      }).toJS;
  return done.future;
}

Future<void> _committed(_Transaction transaction) {
  final done = Completer<void>();
  void fail() {
    if (!done.isCompleted) {
      done.completeError(
        StateError(
          'IndexedDB transaction failed: ${_describe(transaction.error)}',
        ),
      );
    }
  }

  transaction.oncomplete =
      (() {
        if (!done.isCompleted) {
          done.complete();
        }
      }).toJS;
  transaction.onerror = fail.toJS;
  transaction.onabort = fail.toJS;
  return done.future;
}

final class IndexedDbAudimusStore implements AudimusStore {
  IndexedDbAudimusStore({String databaseName = defaultAudimusStoreName})
    : _databaseName = databaseName;

  final String _databaseName;
  Future<_Database>? _database;

  Future<_Database> _open() {
    final factory = _rawFactory;
    if (factory == null) {
      return Future<_Database>.error(
        StateError('IndexedDB is not available in this browser.'),
      );
    }
    final request = _Factory._(factory).open(_databaseName, _databaseVersion);
    final opened = Completer<_Database>();
    request.onupgradeneeded =
        (() {
          _Database._(
            request.result! as JSObject,
          ).createObjectStore(_objectStoreName);
        }).toJS;
    request.onsuccess =
        (() {
          if (!opened.isCompleted) {
            opened.complete(_Database._(request.result! as JSObject));
          }
        }).toJS;
    request.onerror =
        (() {
          if (!opened.isCompleted) {
            opened.completeError(
              StateError('IndexedDB open failed: ${_describe(request.error)}'),
            );
          }
        }).toJS;
    request.onblocked =
        (() {
          if (!opened.isCompleted) {
            opened.completeError(StateError('IndexedDB open was blocked.'));
          }
        }).toJS;
    return opened.future;
  }

  Future<_Database> get _db {
    final cached = _database;
    if (cached != null) {
      return cached;
    }
    final opening = _open();
    _database = opening;
    opening.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_database, opening)) {
          _database = null;
        }
      },
    );
    return opening;
  }

  @override
  Future<String?> read(String key) async {
    final transaction = (await _db).transaction(_objectStoreName, _readOnly);
    final value = await _resultOf(
      transaction.objectStore(_objectStoreName).getValue(key),
    );
    return (value as JSString?)?.toDart;
  }

  @override
  Future<void> write(String key, String value) async {
    final transaction = (await _db).transaction(_objectStoreName, _readWrite);
    final committed = _committed(transaction);
    transaction.objectStore(_objectStoreName).put(value, key);
    await committed;
  }

  @override
  Future<void> delete(String key) async {
    final transaction = (await _db).transaction(_objectStoreName, _readWrite);
    final committed = _committed(transaction);
    transaction.objectStore(_objectStoreName).deleteValue(key);
    await committed;
  }

  @override
  Future<List<String>> keysWithPrefix(String prefix) async {
    final transaction = (await _db).transaction(_objectStoreName, _readOnly);
    final raw = await _resultOf(
      transaction.objectStore(_objectStoreName).getAllKeys(),
    );
    final keys = <String>[
      for (final key in (raw! as JSArray<JSAny?>).toDart)
        if ((key! as JSString).toDart case final text
            when text.startsWith(prefix))
          text,
    ];
    return keys..sort();
  }
}

Future<AudimusStore> openAudimusStore({
  AudimusDirectoryResolver? nativeDirectory,
  String name = defaultAudimusStoreName,
  LogBuffer? log,
}) async {
  final store = IndexedDbAudimusStore(databaseName: name);
  try {
    await store.keysWithPrefix('');
    return store;
  } on Object catch (error) {
    log?.add(
      'store: IndexedDB unavailable (${error.runtimeType}), keeping reports '
      'in memory for this session',
    );
    return MemoryStore();
  }
}
