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
    });

    test('refuses NaN and infinity', () {
      expect(() => canonicalJson(double.nan), throwsArgumentError);
      expect(() => canonicalJson(double.infinity), throwsArgumentError);
      expect(() => canonicalJson(double.negativeInfinity), throwsArgumentError);
    });

    test(
      'refuses integers beyond the safe range',
      () {
        expect(() => canonicalJson(9007199254740992), throwsArgumentError);
        expect(() => canonicalJson(-9007199254740992), throwsArgumentError);
      },
      skip:
          identical(0, 0.0)
              ? 'on JavaScript every whole number is a double'
              : false,
    );

    test('writes a whole double beyond the safe range by the double rules', () {
      expect(canonicalJson(1.152921504606847e18), '1152921504606847000');
      expect(canonicalJson(1e21), '1e+21');
      expect(canonicalJson(-1e22), '-1e+22');
    });

    test('refuses a map or list that contains itself', () {
      final map = <String, Object?>{'a': 1};
      map['self'] = map;
      expect(() => canonicalJson(map), throwsArgumentError);

      final list = <Object?>[1];
      list.add(list);
      expect(() => canonicalJson(list), throwsArgumentError);

      final inner = <String, Object?>{};
      final outer = <String, Object?>{
        'x': [inner],
      };
      inner['back'] = outer;
      expect(() => canonicalJson(outer), throwsArgumentError);
    });

    test('accepts the same container used twice without a cycle', () {
      final shared = <String, Object?>{'a': 1};
      expect(canonicalJson([shared, shared]), '[{"a":1},{"a":1}]');
      expect(
        canonicalJson({'x': shared, 'y': shared}),
        '{"x":{"a":1},"y":{"a":1}}',
      );
    });

    test('refuses a map whose keys are not strings', () {
      expect(
        () => canonicalJson(<Object?, Object?>{1: 'a'}),
        throwsArgumentError,
      );
    });

    test('accepts maps that are not typed to string keys', () {
      expect(
        canonicalJson(<Object?, Object?>{'b': 1, 'a': 2}),
        '{"a":2,"b":1}',
      );
      expect(canonicalJson(<String, int>{'b': 1, 'a': 2}), '{"a":2,"b":1}');
    });

    test('writes doubles the way the reference does', () {
      expect(canonicalJson(0.82), '0.82');
      expect(canonicalJson(100.0), '100');
      expect(canonicalJson(-0.0), '0');
      expect(canonicalJson(1e21), '1e+21');
      expect(canonicalJson(1e20), '100000000000000000000');
      expect(canonicalJson(1.5e300), '1.5e+300');
      expect(canonicalJson(0.000001), '0.000001');
      expect(canonicalJson(1e-7), '1e-7');
      expect(canonicalJson(-2.5e-9), '-2.5e-9');
      expect(canonicalJson(123.456), '123.456');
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
