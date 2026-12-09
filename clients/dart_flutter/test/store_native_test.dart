@TestOn('vm')
library;

import 'dart:io';

import 'package:audimus/audimus.dart';
import 'package:audimus_flutter/audimus_flutter.dart';
import 'package:audimus_flutter/src/store_location.dart'
    show defaultAudimusStoreName;
import 'package:audimus_flutter/src/store_native.dart'
    show
        FileAudimusStore,
        atomicWriteTempSuffix,
        sweepTemporaryFiles,
        writeFileAtomically;
import 'package:flutter_test/flutter_test.dart';

import 'support/store_contract.dart';

Future<Directory> _scratch() async {
  final directory = await Directory.systemTemp.createTemp('audimus-store-');
  addTearDown(() => directory.delete(recursive: true));
  return directory;
}

void main() {
  runStoreContract('file', () async {
    final directory = await _scratch();
    return FileAudimusStore(Directory('${directory.path}/entries'));
  });

  group('file store', () {
    test('keysWithPrefix is empty before anything is written', () async {
      final directory = await _scratch();
      final store = FileAudimusStore(Directory('${directory.path}/missing'));
      expect(await store.keysWithPrefix(''), isEmpty);
    });

    test('a leftover temporary file is not listed as a key', () async {
      final directory = await _scratch();
      final store = FileAudimusStore(directory);
      await store.write('kept', 'value');
      await File(
        '${directory.path}/half.1_0$atomicWriteTempSuffix',
      ).writeAsString('partial');
      expect(await store.keysWithPrefix(''), ['kept']);
    });

    test('a file with an undecodable name is skipped', () async {
      final directory = await _scratch();
      final store = FileAudimusStore(directory);
      await store.write('kept', 'value');
      await File('${directory.path}/%E0%A4%A').writeAsString('broken');
      expect(await store.keysWithPrefix(''), ['kept']);
    });

    test('sweeping removes only temporary files and counts them', () async {
      final directory = await _scratch();
      final store = FileAudimusStore(directory);
      await store.write('kept', 'value');
      await File('${directory.path}/a$atomicWriteTempSuffix').writeAsString('');
      await File('${directory.path}/b$atomicWriteTempSuffix').writeAsString('');

      expect(await sweepTemporaryFiles(directory), 2);
      expect(await store.keysWithPrefix(''), ['kept']);
      expect(await sweepTemporaryFiles(directory), 0);
    });

    test('sweeping a folder that does not exist is harmless', () async {
      final directory = await _scratch();

      expect(
        await sweepTemporaryFiles(Directory('${directory.path}/missing')),
        0,
      );
    });

    test('writeFileAtomically leaves no temporary file behind', () async {
      final directory = await _scratch();
      await writeFileAtomically(File('${directory.path}/a'), [1, 2, 3]);
      final names = [
        for (final entity in directory.listSync())
          entity.uri.pathSegments.where((part) => part.isNotEmpty).last,
      ];
      expect(names, ['a']);
    });
  });

  group('openAudimusStore', () {
    test('needs a directory resolver on native platforms', () async {
      await expectLater(openAudimusStore(), throwsArgumentError);
    });

    test('opens the named folder under the resolved directory', () async {
      final directory = await _scratch();
      final store = await openAudimusStore(
        nativeDirectory: () async => directory.path,
        name: 'feedback',
      );
      await store.write('key', 'value');
      expect(File('${directory.path}/feedback/key').existsSync(), isTrue);
    });

    test('sweeps leftover temporary files and says so in the log', () async {
      final directory = await _scratch();
      final folder = Directory('${directory.path}/$defaultAudimusStoreName')
        ..createSync();
      File('${folder.path}/old$atomicWriteTempSuffix').writeAsStringSync('x');
      final log = LogBuffer();

      await openAudimusStore(
        nativeDirectory: () async => directory.path,
        log: log,
      );

      expect(folder.listSync(), isEmpty);
      expect(log.lines().single, contains('swept 1 leftover'));
    });
  });
}
