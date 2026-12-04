import 'dart:math';

import 'generated/models.g.dart';
import 'generated/protocol.g.dart';

final class IdempotencyKeys {
  IdempotencyKeys([Random? random]) : _random = random ?? Random.secure();

  static final RegExp _pattern = RegExp(
    SchemaLimits.reportIdempotencyKeyPattern,
  );

  final Random _random;

  String create() {
    const alphabet = Protocol.idempotencyKeyAlphabet;
    final buffer = StringBuffer(Protocol.idempotencyKeyPrefix);
    for (var index = 0; index < Protocol.idempotencyKeyRandomLength; index++) {
      buffer.write(alphabet[_random.nextInt(alphabet.length)]);
    }
    return buffer.toString();
  }

  static String screenshot(String parent, int number) =>
      '$parent${Protocol.idempotencyKeyScreenshotSuffix}$number';

  static String diagnostics(String parent) =>
      '$parent${Protocol.idempotencyKeyDiagnosticsSuffix}';

  static bool isValid(String key) => _pattern.hasMatch(key);
}
