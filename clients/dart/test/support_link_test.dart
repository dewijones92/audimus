import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

void main() {
  group('usableSupportUrl', () {
    test('returns the page as a Uri', () {
      expect(
        usableSupportUrl('https://ko-fi.com/example-org'),
        Uri.parse('https://ko-fi.com/example-org'),
      );
    });

    test('trims the value before reading it', () {
      expect(
        usableSupportUrl('  https://ko-fi.com/example-org\n'),
        Uri.parse('https://ko-fi.com/example-org'),
      );
    });

    test('keeps the query and the fragment', () {
      final url = usableSupportUrl('https://ko-fi.com/example-org?a=1#top');
      expect(url!.query, 'a=1');
      expect(url.fragment, 'top');
    });

    test('nothing configured means no link', () {
      expect(usableSupportUrl(null), isNull);
      expect(usableSupportUrl(''), isNull);
    });

    test('plain http means no link', () {
      expect(usableSupportUrl('http://ko-fi.com/example-org'), isNull);
    });

    test('credentials mean no link', () {
      expect(usableSupportUrl('https://user@ko-fi.com/example-org'), isNull);
    });
  });
}
