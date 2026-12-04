import 'generated/protocol.g.dart';
import 'store.dart';

final class DiagnosticsMemory {
  DiagnosticsMemory(this._store);

  static const String _yes = 'yes';
  static const String _no = 'no';

  final AudimusStore _store;

  Future<bool> read() async =>
      await _store.read(Protocol.storageDiagnosticsChoice) == _yes;

  Future<void> write(bool included) =>
      _store.write(Protocol.storageDiagnosticsChoice, included ? _yes : _no);
}
