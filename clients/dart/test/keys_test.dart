import 'dart:math';

import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

void main() {
  group('IdempotencyKeys', () {
    test('a new key has the prefix, the length and only the alphabet', () {
      final key = IdempotencyKeys(Random(1)).create();
      expect(key, startsWith(Protocol.idempotencyKeyPrefix));
      expect(
        key.length,
        Protocol.idempotencyKeyPrefix.length +
            Protocol.idempotencyKeyRandomLength,
      );
      final body = key.substring(Protocol.idempotencyKeyPrefix.length);
      for (final character in body.split('')) {
        expect(Protocol.idempotencyKeyAlphabet, contains(character));
      }
    });

    test('the alphabet leaves out the letters that look like digits', () {
      for (final letter in ['i', 'l', 'o', 'u']) {
        expect(Protocol.idempotencyKeyAlphabet, isNot(contains(letter)));
      }
      expect(Protocol.idempotencyKeyAlphabet.length, 32);
    });

    test('every generated key is valid', () {
      final keys = IdempotencyKeys(Random(2));
      for (var index = 0; index < 200; index++) {
        expect(IdempotencyKeys.isValid(keys.create()), isTrue);
      }
    });

    test('keys differ from one call to the next', () {
      final keys = IdempotencyKeys(Random(3));
      final seen = {for (var index = 0; index < 500; index++) keys.create()};
      expect(seen.length, 500);
    });

    test('the same seed gives the same sequence', () {
      expect(
        IdempotencyKeys(Random(4)).create(),
        IdempotencyKeys(Random(4)).create(),
      );
    });

    test('the default source of randomness works', () {
      expect(IdempotencyKeys.isValid(IdempotencyKeys().create()), isTrue);
    });

    test('derived keys are valid and distinct', () {
      final parent = IdempotencyKeys(Random(5)).create();
      final derived = [
        IdempotencyKeys.screenshot(parent, 1),
        IdempotencyKeys.screenshot(parent, 2),
        IdempotencyKeys.diagnostics(parent),
      ];
      expect(derived.toSet().length, 3);
      for (final key in derived) {
        expect(IdempotencyKeys.isValid(key), isTrue);
        expect(key, startsWith(parent));
      }
    });
  });
}
