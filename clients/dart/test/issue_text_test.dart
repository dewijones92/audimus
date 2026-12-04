import 'package:audimus/audimus.dart';
import 'package:audimus/src/text.dart';
import 'package:test/test.dart';

PublicReport _report(String note, {ReportItem? item}) => PublicReport(
  note: note,
  app: 'example-app',
  appVersion: '1.2.3',
  platform: 'android',
  item: item,
);

void main() {
  group('fillTemplate', () {
    test('fills known placeholders and leaves unknown ones', () {
      expect(
        fillTemplate('{a} and {b} and {c}', {'a': '1', 'b': '2'}),
        '1 and 2 and {c}',
      );
    });

    test('does not fill placeholders that appear inside inserted text', () {
      expect(fillTemplate('{a} {b}', {'a': '{b}', 'b': 'x'}), '{b} x');
    });
  });

  group('titleFromNote', () {
    test('uses the first line that has any text', () {
      expect(titleFromNote('\n \t\nHello there\nSecond line'), 'Hello there');
    });

    test('collapses runs of spaces and tabs', () {
      expect(titleFromNote('a \t  b'), 'a b');
    });

    test('falls back when the note has no text', () {
      expect(titleFromNote(' \n\t '), IssueTemplate.titleFallback);
    });

    test('keeps a title of exactly the limit', () {
      final exact = 'x' * IssueTemplate.titleMaxLength;
      expect(titleFromNote(exact), exact);
    });

    test('cuts a longer title to the limit including the ellipsis', () {
      final title = titleFromNote('x' * 200);
      expect(codePointCount(title), IssueTemplate.titleMaxLength);
      expect(title.endsWith(IssueTemplate.ellipsis), isTrue);
    });

    test('counts an emoji as one character when cutting', () {
      final title = titleFromNote('\u{1F389}' * 200);
      expect(title.runes.length, IssueTemplate.titleMaxLength);
      expect(title.startsWith('\u{1F389}' * 79), isTrue);
    });

    test('does not leave a space before the ellipsis', () {
      final title = titleFromNote('${'a' * 78} bbbbbbbbbb');
      expect(title, '${'a' * 78}${IssueTemplate.ellipsis}');
    });
  });

  group('issueBody', () {
    test('never contains an email address or any attachment text', () {
      final body = issueBody(_report('Hello'), 'fb_ABCDEF');
      expect(body, isNot(contains('@')));
      expect(body, contains('example-app 1.2.3 · android'));
    });

    test('adds the item label to the facts line', () {
      final body = issueBody(
        _report('Hi', item: const ReportItem(title: 'Gran Vals', id: 'p-1')),
        null,
      );
      expect(body, contains('· Gran Vals'));
      expect(body, isNot(contains('p-1')));
    });

    test('leaves out the reference when there is none', () {
      expect(issueBody(_report('Hi'), null), isNot(contains('\u{1F516}')));
    });
  });

  group('githubNewIssueUrl', () {
    test('stays within the limit for a very long note', () {
      final url = githubNewIssueUrl(
        'example-org/example-app',
        _report('word ' * 900),
        Protocol.githubMaxUrlLength,
      );
      expect(url.length, lessThanOrEqualTo(Protocol.githubMaxUrlLength));
      expect(url, contains('%E2%80%A6'));
    });

    test('keeps a short note whole', () {
      final url = githubNewIssueUrl(
        'example-org/example-app',
        _report('Love it'),
        Protocol.githubMaxUrlLength,
      );
      expect(
        url,
        startsWith(
          'https://github.com/example-org/example-app/issues/new?title=Love%20it&body=',
        ),
      );
      expect(url, isNot(contains('%E2%80%A6')));
    });

    test('never cuts in the middle of an emoji', () {
      final url = githubNewIssueUrl(
        'example-org/example-app',
        _report('Title line\n${'\u{1F389}' * 500}'),
        600,
      );
      expect(url.length, lessThanOrEqualTo(600));
      final body = Uri.parse(url).queryParameters['body']!;
      expect(body, isNot(contains('�')));
      expect(body, contains('\u{1F389}'));
    });

    test('fits a small limit when the title is short', () {
      final url = githubNewIssueUrl(
        'example-org/example-app',
        _report('Short\n${'word ' * 200}'),
        300,
      );
      expect(url.length, lessThanOrEqualTo(300));
      expect(url, contains('title=Short'));
    });
  });
}
