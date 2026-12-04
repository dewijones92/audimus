abstract interface class AudimusStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);

  Future<List<String>> keysWithPrefix(String prefix);
}

final class MemoryStore implements AudimusStore {
  final Map<String, String> _values = <String, String>{};

  Map<String, String> get snapshot => Map<String, String>.unmodifiable(_values);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<List<String>> keysWithPrefix(String prefix) async =>
      _values.keys.where((key) => key.startsWith(prefix)).toList()..sort();
}
