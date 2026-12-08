import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

void main() {
  final plain = testConfig();
  final trusted = testConfig(trustedDevice: true);

  group('opening', () {
    test('starts empty with both ticks off and no item', () {
      final state = SheetState.open(plain);
      expect(state.note, isEmpty);
      expect(state.includeScreenshot, isFalse);
      expect(state.includeDiagnostics, isFalse);
      expect(state.item, isNull);
      expect(state.entryPoint, EntryPoint.menu);
      expect(state.kind, ReportKind.feedback);
    });

    test(
      'the screenshot tick starts off even when diagnostics are remembered',
      () {
        final state = SheetState.open(plain, rememberedDiagnostics: true);
        expect(state.includeDiagnostics, isTrue);
        expect(state.includeScreenshot, isFalse);
      },
    );

    test(
      'opened from an item it carries that item and the item entry point',
      () {
        final state = SheetState.open(
          plain,
          item: const ReportItem(kind: 'piece', id: 'p-1', title: 'Gran Vals'),
        );
        expect(state.item?.title, 'Gran Vals');
        expect(state.entryPoint, EntryPoint.item);
      },
    );

    test('an explicit entry point wins', () {
      expect(
        SheetState.open(plain, entryPoint: EntryPoint.settings).entryPoint,
        EntryPoint.settings,
      );
    });

    test(
      'opened after a crash it is a crash note with the prefilled words',
      () {
        final state = SheetState.open(
          plain,
          crash: const CrashInfo(errorType: 'StateError'),
        );
        expect(state.kind, ReportKind.crash);
        expect(state.entryPoint, EntryPoint.crash);
        expect(
          state.note,
          const AudimusStringsEn().crashPrefill(
            app: 'example-app',
            errorType: 'StateError',
          ),
        );
      },
    );
  });

  group('the item chip', () {
    test('can be removed and attached again', () {
      final opened = SheetState.open(plain, item: const ReportItem(id: 'p-1'));
      final removed = opened.removeItem();
      expect(removed.item, isNull);
      expect(removed.attachItem(const ReportItem(id: 'p-2')).item?.id, 'p-2');
    });

    test('removing it leaves everything else alone', () {
      final state =
          SheetState.open(plain, item: const ReportItem(id: 'p-1'))
              .withNote('hello')
              .withEmail('a@b.co')
              .withScreenshot(true)
              .removeItem();
      expect(state.note, 'hello');
      expect(state.email, 'a@b.co');
      expect(state.includeScreenshot, isTrue);
    });
  });

  group('keeping a note private', () {
    test('is hidden and ignored on a device that is not trusted', () {
      final state = SheetState.open(plain).withKeepPrivate(true);
      expect(state.keepPrivateVisible, isFalse);
      expect(state.keepPrivateTicked, isFalse);
      expect(state.keepPrivate, isFalse);
      expect(state.publicNoticeRequired, isTrue);
    });

    test('is shown and ticked by default on a trusted device', () {
      final state = SheetState.open(trusted);
      expect(state.keepPrivateVisible, isTrue);
      expect(state.keepPrivateTicked, isTrue);
      expect(state.keepPrivate, isTrue);
      expect(state.publicNoticeRequired, isFalse);
    });

    test('can be unticked, which makes the note public again', () {
      final state = SheetState.open(trusted).withKeepPrivate(false);
      expect(state.keepPrivate, isFalse);
      expect(state.publicNoticeRequired, isTrue);
    });
  });

  group('canSend', () {
    SheetState withNote(String note) => SheetState.open(plain).withNote(note);

    test('needs a note with some text', () {
      expect(withNote('').canSend, isFalse);
      expect(withNote(' \n\t').canSend, isFalse);
      expect(withNote('hi').canSend, isTrue);
    });

    test('allows exactly the maximum length and no more', () {
      expect(withNote('a' * SchemaLimits.reportNoteMaxLength).canSend, isTrue);
      final tooLong = withNote('a' * (SchemaLimits.reportNoteMaxLength + 1));
      expect(tooLong.noteTooLong, isTrue);
      expect(tooLong.canSend, isFalse);
    });

    test('counts characters, not UTF-16 units', () {
      final state = withNote('\u{1F389}' * SchemaLimits.reportNoteMaxLength);
      expect(state.noteTooLong, isFalse);
      expect(state.canSend, isTrue);
    });

    test('ignores spaces around the note when measuring it', () {
      final state = withNote('  ${'a' * SchemaLimits.reportNoteMaxLength}  ');
      expect(state.canSend, isTrue);
    });

    test('an empty email is fine, a wrong one is not', () {
      expect(withNote('hi').withEmail('').canSend, isTrue);
      expect(withNote('hi').withEmail('   ').canSend, isTrue);
      expect(withNote('hi').withEmail('nope').canSend, isFalse);
      expect(withNote('hi').withEmail('nope').emailValid, isFalse);
      expect(withNote('hi').withEmail(' a@b.co ').canSend, isTrue);
    });
  });

  group('the GitHub link', () {
    test('is hidden until there is a note', () {
      expect(SheetState.open(plain).githubLinkVisible, isFalse);
      expect(SheetState.open(plain).githubUrl(), isNull);
    });

    test('is hidden for a note kept private', () {
      final state = SheetState.open(trusted).withNote('private thought');
      expect(state.githubLinkVisible, isFalse);
      expect(state.githubUrl(), isNull);
    });

    test('points at the app repository with the note filled in', () {
      final url = SheetState.open(plain).withNote('Love it').githubUrl()!;
      expect(
        url,
        startsWith(
          'https://github.com/example-org/example-app/issues/new?title=Love%20it',
        ),
      );
    });

    test('never includes the email address', () {
      final url =
          SheetState.open(
            plain,
          ).withNote('Love it').withEmail('person@example.com').githubUrl()!;
      expect(url, isNot(contains('person')));
      expect(url, isNot(contains('example.com')));
    });
  });

  group('changing one thing', () {
    test('does not change the original', () {
      final original = SheetState.open(plain);
      original
          .withNote('x')
          .withEmail('y')
          .withDiagnostics(true)
          .withScreenshot(true);
      expect(original.note, isEmpty);
      expect(original.email, isEmpty);
      expect(original.includeDiagnostics, isFalse);
      expect(original.includeScreenshot, isFalse);
    });
  });
}
