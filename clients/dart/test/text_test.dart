import 'package:audimus/src/text.dart';
import 'package:test/test.dart';

void main() {
  group('trimAscii', () {
    test('removes every ASCII whitespace character at both ends', () {
      expect(trimAscii(' \t\r\n\f\vhello \t\r\n\f\v'), 'hello');
    });

    test('keeps inner whitespace and non-ASCII spaces', () {
      expect(trimAscii('a  b'), 'a  b');
      expect(trimAscii(' a '), ' a ');
    });

    test('empties a whitespace-only string', () {
      expect(trimAscii(' \n\t '), '');
    });

    test('trimAsciiEnd leaves the start alone', () {
      expect(trimAsciiEnd('  a  '), '  a');
    });
  });

  group('code points', () {
    test('count an emoji as one', () {
      expect(codePointCount('a\u{1F389}b'), 3);
      expect('a\u{1F389}b'.length, 4);
    });

    test('takeCodePoints never splits a surrogate pair', () {
      expect(takeCodePoints('a\u{1F389}b', 2), 'a\u{1F389}');
    });

    test('truncateCodePoints leaves short text alone', () {
      expect(truncateCodePoints('abc', 5), 'abc');
      expect(truncateCodePoints('abcdef', 3), 'abc');
    });
  });

  group('looksLikeEmail', () {
    test('accepts ordinary addresses', () {
      expect(looksLikeEmail('person@example.com'), isTrue);
      expect(looksLikeEmail('a.b+c@sub.example.co.uk'), isTrue);
    });

    test('rejects text that is not an address', () {
      expect(looksLikeEmail('person'), isFalse);
      expect(looksLikeEmail('person@example'), isFalse);
      expect(looksLikeEmail('a b@example.com'), isFalse);
      expect(looksLikeEmail('@example.com'), isFalse);
    });

    test('rejects an address that is too long', () {
      expect(looksLikeEmail('${'a' * 250}@example.com'), isFalse);
    });
  });
}
