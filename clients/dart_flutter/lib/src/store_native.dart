import 'dart:convert';
import 'dart:io';

import 'package:audimus/audimus.dart';

import 'store_location.dart';

const String atomicWriteTempSuffix = '.part';

int _writeSequence = 0;

Future<void> writeFileAtomically(File target, List<int> bytes) async {
  final temporary = File(
    '${target.path}.${pid}_${_writeSequence++}$atomicWriteTempSuffix',
  );
  await temporary.parent.create(recursive: true);
  await temporary.writeAsBytes(bytes, flush: true);
  await temporary.rename(target.path);
}

Future<int> sweepTemporaryFiles(Directory directory, {LogBuffer? log}) async {
  if (!await directory.exists()) {
    return 0;
  }
  var swept = 0;
  await for (final entity in directory.list()) {
    if (entity is! File || !entity.path.endsWith(atomicWriteTempSuffix)) {
      continue;
    }
    try {
      await entity.delete();
      swept++;
    } on FileSystemException catch (error) {
      log?.add(
        'store sweep kept ${entity.uri.pathSegments.last}: ${error.message}',
      );
    }
  }
  if (swept > 0) {
    log?.add('store swept $swept leftover temporary file(s)');
  }
  return swept;
}

final class FileAudimusStore implements AudimusStore {
  FileAudimusStore(this.directory);

  final Directory directory;

  File _file(String key) =>
      File('${directory.path}/${Uri.encodeComponent(key)}');

  @override
  Future<String?> read(String key) async {
    final file = _file(key);
    if (!await file.exists()) {
      return null;
    }
    return utf8.decode(await file.readAsBytes());
  }

  @override
  Future<void> write(String key, String value) =>
      writeFileAtomically(_file(key), utf8.encode(value));

  @override
  Future<void> delete(String key) async {
    final file = _file(key);
    if (await file.exists()) {
      await file.delete();
    }
  }

  @override
  Future<List<String>> keysWithPrefix(String prefix) async {
    if (!await directory.exists()) {
      return <String>[];
    }
    final keys = <String>[];
    await for (final entity in directory.list()) {
      if (entity is! File) {
        continue;
      }
      final name = entity.uri.pathSegments.last;
      if (name.endsWith(atomicWriteTempSuffix)) {
        continue;
      }
      final String key;
      try {
        key = Uri.decodeComponent(name);
      } on FormatException {
        continue;
      } on ArgumentError {
        continue;
      }
      if (key.startsWith(prefix)) {
        keys.add(key);
      }
    }
    return keys..sort();
  }
}

Future<AudimusStore> openAudimusStore({
  AudimusDirectoryResolver? nativeDirectory,
  String name = defaultAudimusStoreName,
  LogBuffer? log,
}) async {
  final resolve = nativeDirectory;
  if (resolve == null) {
    throw ArgumentError.notNull('nativeDirectory');
  }
  final directory = Directory('${await resolve()}/$name');
  await sweepTemporaryFiles(directory, log: log);
  return FileAudimusStore(directory);
}
