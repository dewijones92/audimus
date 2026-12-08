import 'package:audimus/audimus.dart';
import 'package:test/test.dart';

import 'support/fake_world.dart';

const AudimusStrings _s = AudimusStringsEn();

const Map<String, String> _samples = {
  'app': 'Demo',
  'item': 'Piece',
  'count': '3',
  'errorType': 'StateError',
  'max': '4000',
  'version': '1.4.0',
};

final Map<String, String Function()> _actual = {
  'strings.sheet.title': () => _s.sheetTitle(app: 'Demo'),
  'strings.sheet.intro': () => _s.sheetIntro,
  'strings.sheet.noteLabel': () => _s.sheetNoteLabel,
  'strings.sheet.publicNotice': () => _s.sheetPublicNotice,
  'strings.sheet.shareSummary': () => _s.sheetShareSummary,
  'strings.sheet.itemChip': () => _s.sheetItemChip(item: 'Piece'),
  'strings.sheet.emailLabel': () => _s.sheetEmailLabel,
  'strings.sheet.emailPrivate': () => _s.sheetEmailPrivate,
  'strings.sheet.emailInvalid': () => _s.sheetEmailInvalid,
  'strings.sheet.tickDiagnostics': () => _s.sheetTickDiagnostics,
  'strings.sheet.tickScreenshot': () => _s.sheetTickScreenshot,
  'strings.sheet.attachmentsPrivate': () => _s.sheetAttachmentsPrivate,
  'strings.sheet.githubLink': () => _s.sheetGithubLink,
  'strings.sheet.keepPrivate': () => _s.sheetKeepPrivate,
  'strings.sheet.send': () => _s.sheetSend,
  'strings.sheet.cancel': () => _s.sheetCancel,
  'strings.sheet.noteTooLong': () => _s.sheetNoteTooLong(max: 4000),
  'strings.sheet.saved': () => _s.sheetSaved,
  'strings.sheet.savedOffline': () => _s.sheetSavedOffline,
  'strings.sheet.savedNotConfigured': () => _s.sheetSavedNotConfigured,
  'strings.sheet.saveFailed': () => _s.sheetSaveFailed,
  'strings.sheet.thanks': () => _s.sheetThanks,
  'strings.crash.title': () => _s.crashTitle(app: 'Demo'),
  'strings.crash.intro': () => _s.crashIntro,
  'strings.crash.prefill':
      () => _s.crashPrefill(app: 'Demo', errorType: 'StateError'),
  'strings.askOnce.question': () => _s.askOnceQuestion,
  'strings.askOnce.detail': () => _s.askOnceDetail,
  'strings.askOnce.yes': () => _s.askOnceYes,
  'strings.askOnce.no': () => _s.askOnceNo,
  'strings.askOnce.thanksYes': () => _s.askOnceThanksYes,
  'strings.askOnce.thanksNo': () => _s.askOnceThanksNo,
  'strings.askOnce.settingsLabel': () => _s.askOnceSettingsLabel,
  'strings.askOnce.settingsOn': () => _s.askOnceSettingsOn,
  'strings.askOnce.settingsOff': () => _s.askOnceSettingsOff,
  'strings.outbox.waiting': () => _s.outboxWaiting(count: 3),
  'strings.outbox.waitingLong': () => _s.outboxWaitingLong(count: 3),
  'strings.outbox.sending': () => _s.outboxSending,
  'strings.outbox.allSent': () => _s.outboxAllSent,
  'strings.receipt.listTitle': () => _s.receiptListTitle,
  'strings.receipt.empty': () => _s.receiptEmpty,
  'strings.receipt.waiting': () => _s.receiptWaiting,
  'strings.receipt.checking': () => _s.receiptChecking,
  'strings.receipt.live': () => _s.receiptLive,
  'strings.receipt.shipped': () => _s.receiptShipped(version: '1.4.0'),
  'strings.receipt.closed': () => _s.receiptClosed,
  'strings.receipt.refused': () => _s.receiptRefused,
  'strings.support.label': () => _s.supportLabel(app: 'Demo'),
  'tips.sheet.notePlaceholder': () => _s.tipSheetNotePlaceholder,
  'tips.sheet.emailPlaceholder': () => _s.tipSheetEmailPlaceholder,
  'tips.sheet.removeItem': () => _s.tipSheetRemoveItem(item: 'Piece'),
  'tips.sheet.githubHint': () => _s.tipSheetGithubHint,
  'tips.sheet.closeLabel': () => _s.tipSheetCloseLabel,
  'tips.receipt.openIssue': () => _s.tipReceiptOpenIssue,
  'tips.support.opensInBrowser': () => _s.tipSupportOpensInBrowser(app: 'Demo'),
};

Map<String, String> _leaves(Map<String, Object?> node, [String prefix = '']) {
  final found = <String, String>{};
  for (final entry in node.entries) {
    final path = prefix.isEmpty ? entry.key : '$prefix.${entry.key}';
    final value = entry.value;
    if (value is Map<String, Object?>) {
      found.addAll(_leaves(value, path));
    } else {
      found[path] = value! as String;
    }
  }
  return found;
}

String _fill(String template) => template.replaceAllMapped(
  RegExp(r'\{([A-Za-z0-9_]+)\}'),
  (match) => _samples[match.group(1)] ?? match.group(0)!,
);

void main() {
  final file =
      readContractJson('strings/sheet.en.json')! as Map<String, Object?>;
  final leaves = _leaves({'strings': file['strings'], 'tips': file['tips']});

  test('every string in the wording file has an accessor, and the reverse', () {
    expect(_actual.keys.toSet(), leaves.keys.toSet());
  });

  for (final entry in leaves.entries) {
    test('${entry.key} matches the wording file', () {
      expect(_actual[entry.key]!(), _fill(entry.value));
    });
  }

  test('every string starts with something that is not a plain character', () {
    for (final entry in leaves.entries.where(
      (e) => e.key.startsWith('strings.'),
    )) {
      expect(entry.value.runes.first, greaterThan(0x7f), reason: entry.key);
    }
  });

  test('every string splits into an emoji and its text', () {
    for (final entry in leaves.entries.where(
      (e) => e.key.startsWith('strings.'),
    )) {
      final split = splitLeadingEmoji(entry.value);
      expect(split.emoji, isNotEmpty, reason: entry.key);
      expect(split.text, isNotEmpty, reason: entry.key);
      expect('${split.emoji} ${split.text}', entry.value, reason: entry.key);
    }
  });

  test('tips are plain text', () {
    for (final entry in leaves.entries.where(
      (e) => e.key.startsWith('tips.'),
    )) {
      expect(
        entry.value.runes.every((rune) => rune < 0x1F000),
        isTrue,
        reason: entry.key,
      );
    }
  });

  test(
    'every declared placeholder has a sample so nothing is left unfilled',
    () {
      final declared =
          (file['placeholders']! as Map<String, Object?>).keys.toSet();
      expect(declared, _samples.keys.toSet());
      for (final entry in leaves.entries) {
        expect(_actual[entry.key]!(), isNot(contains('{')), reason: entry.key);
      }
    },
  );
}
