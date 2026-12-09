import 'dart:math';

import 'package:audimus/audimus.dart';

const String installIdStorageKey = 'audimus.flutter.installId';

const int installIdLength = 16;

Future<String> audimusInstallId(
  AudimusStore store, {
  Random? random,
  LogBuffer? log,
}) async {
  try {
    final existing = await store.read(installIdStorageKey);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
  } on Object catch (error) {
    log?.add('install id not read: ${error.runtimeType}');
  }
  final source = random ?? Random.secure();
  final id =
      List<String>.generate(
        installIdLength,
        (_) => source.nextInt(16).toRadixString(16),
      ).join();
  try {
    await store.write(installIdStorageKey, id);
  } on Object catch (error) {
    log?.add('install id not saved: ${error.runtimeType}');
  }
  return id;
}
