import 'generated/protocol.g.dart';
import 'store.dart';

enum CrashChoice { unset, always, never }

final class CrashConsent {
  CrashConsent(this._store);

  final AudimusStore _store;

  Future<CrashChoice> read() async {
    final raw = await _store.read(Protocol.storageCrashChoice);
    return CrashChoice.values.asNameMap()[raw] ?? CrashChoice.unset;
  }

  Future<void> write(CrashChoice choice) {
    if (choice == CrashChoice.unset) {
      return _store.delete(Protocol.storageCrashChoice);
    }
    return _store.write(Protocol.storageCrashChoice, choice.name);
  }
}
