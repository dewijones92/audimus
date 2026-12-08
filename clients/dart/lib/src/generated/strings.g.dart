// dart format off

abstract interface class AudimusStrings {
  String sheetTitle({required String app});
  String get sheetIntro;
  String get sheetNoteLabel;
  String get sheetPublicNotice;
  String get sheetShareSummary;
  String sheetItemChip({required String item});
  String get sheetEmailLabel;
  String get sheetEmailPrivate;
  String get sheetEmailInvalid;
  String get sheetTickDiagnostics;
  String get sheetTickScreenshot;
  String get sheetAttachmentsPrivate;
  String get sheetGithubLink;
  String get sheetKeepPrivate;
  String get sheetSend;
  String get sheetCancel;
  String sheetNoteTooLong({required int max});
  String get sheetSaved;
  String get sheetSavedOffline;
  String get sheetSaveFailed;
  String get sheetThanks;
  String crashTitle({required String app});
  String get crashIntro;
  String crashPrefill({required String app, required String errorType});
  String get askOnceQuestion;
  String get askOnceDetail;
  String get askOnceYes;
  String get askOnceNo;
  String get askOnceThanksYes;
  String get askOnceThanksNo;
  String get askOnceSettingsLabel;
  String get askOnceSettingsOn;
  String get askOnceSettingsOff;
  String outboxWaiting({required int count});
  String outboxWaitingLong({required int count});
  String get outboxSending;
  String get outboxAllSent;
  String get receiptListTitle;
  String get receiptEmpty;
  String get receiptWaiting;
  String get receiptChecking;
  String get receiptLive;
  String receiptShipped({required String version});
  String get receiptRefused;
  String supportLabel({required String app});
  String get tipSheetNotePlaceholder;
  String get tipSheetEmailPlaceholder;
  String tipSheetRemoveItem({required String item});
  String get tipSheetGithubHint;
  String get tipSheetCloseLabel;
  String get tipReceiptOpenIssue;
  String tipSupportOpensInBrowser({required String app});
}

final class AudimusStringsEn implements AudimusStrings {
  const AudimusStringsEn();

  @override
  String sheetTitle({required String app}) => '💬 Share your thoughts about ${app}';

  @override
  String get sheetIntro => '🙌 Tell us what\'s working, what isn\'t, or what you\'d love to see.';

  @override
  String get sheetNoteLabel => '✏️ Your note';

  @override
  String get sheetPublicNotice => '🌍 Your note is posted as a public issue on GitHub so everyone can see it, add ideas and follow along. Please leave out anything private.';

  @override
  String get sheetShareSummary => '📋 We share your note, the app name and version, and your device type.';

  @override
  String sheetItemChip({required String item}) => '📌 About: ${item}';

  @override
  String get sheetEmailLabel => '📧 Reply email (optional)';

  @override
  String get sheetEmailPrivate => '🔒 Only used if we need to ask you something. It is never put in the public issue.';

  @override
  String get sheetEmailInvalid => '⚠️ That email address doesn\'t look quite right.';

  @override
  String get sheetTickDiagnostics => '🧰 Include diagnostics to help us fix this';

  @override
  String get sheetTickScreenshot => '📷 Attach a screenshot';

  @override
  String get sheetAttachmentsPrivate => '🔒 Diagnostics and screenshots stay private. They are never put in the public issue.';

  @override
  String get sheetGithubLink => '🐙 Post with my own GitHub account';

  @override
  String get sheetKeepPrivate => '🔒 Keep this one private';

  @override
  String get sheetSend => '📤 Send';

  @override
  String get sheetCancel => '↩️ Not now';

  @override
  String sheetNoteTooLong({required int max}) => '⚠️ That\'s a little long. Please keep it under ${max} characters.';

  @override
  String get sheetSaved => '✅ Saved, sending…';

  @override
  String get sheetSavedOffline => '✅ Saved on this device. It will send when there\'s signal.';

  @override
  String get sheetSaveFailed => '⚠️ We couldn\'t save that. Please try again.';

  @override
  String get sheetThanks => '🙏 Thank you, this helps everyone.';

  @override
  String crashTitle({required String app}) => '💥 ${app} stopped unexpectedly';

  @override
  String get crashIntro => '🙏 Sorry about that! A few words about what you were doing would help us fix it.';

  @override
  String crashPrefill({required String app, required String errorType}) => '💥 ${app} stopped while I was… (${errorType})';

  @override
  String get askOnceQuestion => '🙌 Send crash reports automatically to help fix bugs?';

  @override
  String get askOnceDetail => '🔒 Reports stay private and only hold technical details, such as the error and the app version. You can change this any time in Settings.';

  @override
  String get askOnceYes => '✅ Yes, always';

  @override
  String get askOnceNo => '🙅 No thanks';

  @override
  String get askOnceThanksYes => '🎉 Thank you, that really helps.';

  @override
  String get askOnceThanksNo => '👍 No problem, we won\'t send anything.';

  @override
  String get askOnceSettingsLabel => '🛟 Send crash reports automatically';

  @override
  String get askOnceSettingsOn => '✅ On';

  @override
  String get askOnceSettingsOff => '⚪ Off';

  @override
  String outboxWaiting({required int count}) => '📤 ${count} waiting';

  @override
  String outboxWaitingLong({required int count}) => '📤 ${count} waiting, will send when there\'s signal';

  @override
  String get outboxSending => '⏳ Sending…';

  @override
  String get outboxAllSent => '✅ All sent, thank you!';

  @override
  String get receiptListTitle => '📬 My feedback';

  @override
  String get receiptEmpty => '📭 You haven\'t sent any feedback yet.';

  @override
  String get receiptWaiting => '📤 Waiting to send';

  @override
  String get receiptChecking => '⏳ Having a quick check first';

  @override
  String get receiptLive => '✅ Posted! 🎉 Follow it here';

  @override
  String receiptShipped({required String version}) => '🚀 Shipped in v${version}, thanks to you!';

  @override
  String get receiptRefused => '🙁 Sorry, we couldn\'t accept that one.';

  @override
  String supportLabel({required String app}) => '❤️ Support ${app}';

  @override
  String get tipSheetNotePlaceholder => 'What would you like to tell us?';

  @override
  String get tipSheetEmailPlaceholder => 'name@example.com';

  @override
  String tipSheetRemoveItem({required String item}) => 'Remove ${item} from this note';

  @override
  String get tipSheetGithubHint => 'Opens GitHub with your note filled in, so you can post it under your own name. Diagnostics and screenshots are never included.';

  @override
  String get tipSheetCloseLabel => 'Close feedback';

  @override
  String get tipReceiptOpenIssue => 'Open the issue on GitHub';

  @override
  String tipSupportOpensInBrowser({required String app}) => 'Opens a page in your browser where you can support ${app}.';
}
