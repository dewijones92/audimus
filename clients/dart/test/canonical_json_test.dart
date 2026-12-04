import 'package:audimus/audimus.dart';
import 'package:audimus/src/text.dart';
import 'package:test/test.dart';

void main() {
  group('canonicalJson', () {
    test('sorts keys at every depth and writes no spaces', () {
      expect(
        canonicalJson({
          'b': 1,
          'a': {'z': true, 'y': null},
          'c': [3, 2, 1],
        }),
        '{"a":{"y":null,"z":true},"b":1,"c":[3,2,1]}',
      );
    });

    test('keeps list order', () {
      expect(canonicalJson(['b', 'a']), '["b","a"]');
    });

    test('writes non-ASCII characters raw', () {
      expect(canonicalJson('café \u{1F389}'), '"café \u{1F389}"');
    });

    test('escapes quotes, backslashes and short control characters', () {
      expect(canonicalJson('"\\\b\f\n\r\t'), r'"\"\\\b\f\n\r\t"');
    });

    test('escapes other control characters as lower-case \\u escapes', () {
      expect(canonicalJson('\u0001\u000b\u001f'), r'"\u0001\u000b\u001f"');
    });

    test('leaves DEL and line separators alone', () {
      expect(canonicalJson('\u007f '), '"\u007f "');
    });

    test('writes negative and large whole numbers plainly', () {
      expect(
        canonicalJson([-5, 0, 9007199254740991]),
        '[-5,0,9007199254740991]',
      );
    });

    test('sorts keys by code point rather than UTF-16 unit', () {
      expect(
        canonicalJson({'\u{1F600}': 1, '～': 2, 'Z': 3}),
        '{"Z":3,"～":2,"\u{1F600}":1}',
      );
    });

    test('refuses a value that is not JSON', () {
      expect(() => canonicalJson(Object()), throwsArgumentError);
      expect(() => canonicalJson(1.5), throwsArgumentError);
    });

    test('is stable however the map was built', () {
      final first = <String, Object?>{'a': 1, 'b': 2};
      final second = <String, Object?>{'b': 2, 'a': 1};
      expect(canonicalJson(first), canonicalJson(second));
    });
  });

  group('compareCodePoints', () {
    test('orders by code point and by length', () {
      expect(compareCodePoints('a', 'b'), lessThan(0));
      expect(compareCodePoints('b', 'a'), greaterThan(0));
      expect(compareCodePoints('a', 'a'), 0);
      expect(compareCodePoints('a', 'ab'), lessThan(0));
      expect(compareCodePoints('ab', 'a'), greaterThan(0));
      expect(compareCodePoints('～', '\u{1F600}'), lessThan(0));
    });
  });
}
