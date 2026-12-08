// dart format off

/// The wording a feedback sheet shows. Every member is one string of the contract, and a placeholder in a string is a named parameter.
abstract interface class AudimusStrings {
  /// Wording for `strings.sheet.title`. In the English text it reads: "💬 Share your thoughts about {app}"
  String sheetTitle({required String app});
  /// Wording for `strings.sheet.intro`. In the English text it reads: "🙌 Tell us what's working, what isn't, or what you'd love to see."
  String get sheetIntro;
  /// Wording for `strings.sheet.noteLabel`. In the English text it reads: "✏️ Your note"
  String get sheetNoteLabel;
  /// Wording for `strings.sheet.publicNotice`. In the English text it reads: "🌍 Your note is posted as a public issue on GitHub so everyone can see it, add ideas and follow along. Please leave out anything private."
  String get sheetPublicNotice;
  /// Wording for `strings.sheet.shareSummary`. In the English text it reads: "📋 We receive your note, the app name, version and build, your device type and system version, a random id for this install, and the version of this kit. After a crash we also receive the error and its stack trace. If your note is public, only the note, the app name and version, your device type and the item you are writing about go into the public issue. Everything else stays private, and a crash report is private all through."
  String get sheetShareSummary;
  /// Wording for `strings.sheet.itemChip`. In the English text it reads: "📌 About: {item}"
  String sheetItemChip({required String item});
  /// Wording for `strings.sheet.emailLabel`. In the English text it reads: "📧 Reply email (optional)"
  String get sheetEmailLabel;
  /// Wording for `strings.sheet.emailPrivate`. In the English text it reads: "🔒 Only used if we need to ask you something. It is never put in the public issue."
  String get sheetEmailPrivate;
  /// Wording for `strings.sheet.emailInvalid`. In the English text it reads: "⚠️ That email address doesn't look quite right."
  String get sheetEmailInvalid;
  /// Wording for `strings.sheet.tickDiagnostics`. In the English text it reads: "🧰 Include diagnostics to help us fix this"
  String get sheetTickDiagnostics;
  /// Wording for `strings.sheet.tickScreenshot`. In the English text it reads: "📷 Attach a screenshot"
  String get sheetTickScreenshot;
  /// Wording for `strings.sheet.attachmentsPrivate`. In the English text it reads: "🔒 Diagnostics and screenshots stay private. They are never put in the public issue."
  String get sheetAttachmentsPrivate;
  /// Wording for `strings.sheet.githubLink`. In the English text it reads: "🐙 Post with my own GitHub account"
  String get sheetGithubLink;
  /// Wording for `strings.sheet.keepPrivate`. In the English text it reads: "🔒 Keep this one private"
  String get sheetKeepPrivate;
  /// Wording for `strings.sheet.send`. In the English text it reads: "📤 Send"
  String get sheetSend;
  /// Wording for `strings.sheet.cancel`. In the English text it reads: "↩️ Not now"
  String get sheetCancel;
  /// Wording for `strings.sheet.noteTooLong`. In the English text it reads: "⚠️ That's a little long. Please keep it under {max} characters."
  String sheetNoteTooLong({required int max});
  /// Wording for `strings.sheet.saved`. In the English text it reads: "✅ Saved, sending…"
  String get sheetSaved;
  /// Wording for `strings.sheet.savedOffline`. In the English text it reads: "✅ Saved on this device. It will send when there's signal."
  String get sheetSavedOffline;
  /// Wording for `strings.sheet.savedNotConfigured`. In the English text it reads: "✅ Saved on this device. Sending isn't set up in this build."
  String get sheetSavedNotConfigured;
  /// Wording for `strings.sheet.saveFailed`. In the English text it reads: "⚠️ We couldn't save that. Please try again."
  String get sheetSaveFailed;
  /// Wording for `strings.sheet.thanks`. In the English text it reads: "🙏 Thank you, this helps everyone."
  String get sheetThanks;
  /// Wording for `strings.crash.title`. In the English text it reads: "💥 {app} stopped unexpectedly"
  String crashTitle({required String app});
  /// Wording for `strings.crash.intro`. In the English text it reads: "🙏 Sorry about that! A few words about what you were doing would help us fix it."
  String get crashIntro;
  /// Wording for `strings.crash.prefill`. In the English text it reads: "💥 {app} stopped while I was… ({errorType})"
  String crashPrefill({required String app, required String errorType});
  /// Wording for `strings.askOnce.question`. In the English text it reads: "🙌 Send crash reports automatically to help fix bugs?"
  String get askOnceQuestion;
  /// Wording for `strings.askOnce.detail`. In the English text it reads: "🔒 Reports stay private and only hold technical details, such as the error and the app version. You can change this any time in Settings."
  String get askOnceDetail;
  /// Wording for `strings.askOnce.yes`. In the English text it reads: "✅ Yes, always"
  String get askOnceYes;
  /// Wording for `strings.askOnce.no`. In the English text it reads: "🙅 No thanks"
  String get askOnceNo;
  /// Wording for `strings.askOnce.thanksYes`. In the English text it reads: "🎉 Thank you, that really helps."
  String get askOnceThanksYes;
  /// Wording for `strings.askOnce.thanksNo`. In the English text it reads: "👍 No problem, we won't send anything."
  String get askOnceThanksNo;
  /// Wording for `strings.askOnce.settingsLabel`. In the English text it reads: "🛟 Send crash reports automatically"
  String get askOnceSettingsLabel;
  /// Wording for `strings.askOnce.settingsOn`. In the English text it reads: "✅ On"
  String get askOnceSettingsOn;
  /// Wording for `strings.askOnce.settingsOff`. In the English text it reads: "⚪ Off"
  String get askOnceSettingsOff;
  /// Wording for `strings.outbox.waiting`. In the English text it reads: "📤 {count} waiting"
  String outboxWaiting({required int count});
  /// Wording for `strings.outbox.waitingLong`. In the English text it reads: "📤 {count} waiting, will send when there's signal"
  String outboxWaitingLong({required int count});
  /// Wording for `strings.outbox.sending`. In the English text it reads: "⏳ Sending…"
  String get outboxSending;
  /// Wording for `strings.outbox.allSent`. In the English text it reads: "✅ All sent, thank you!"
  String get outboxAllSent;
  /// Wording for `strings.receipt.listTitle`. In the English text it reads: "📬 My feedback"
  String get receiptListTitle;
  /// Wording for `strings.receipt.empty`. In the English text it reads: "📭 You haven't sent any feedback yet."
  String get receiptEmpty;
  /// Wording for `strings.receipt.waiting`. In the English text it reads: "📤 Waiting to send"
  String get receiptWaiting;
  /// Wording for `strings.receipt.checking`. In the English text it reads: "⏳ Having a quick check first"
  String get receiptChecking;
  /// Wording for `strings.receipt.live`. In the English text it reads: "✅ Posted! 🎉 Follow it here"
  String get receiptLive;
  /// Wording for `strings.receipt.shipped`. In the English text it reads: "🚀 Shipped in v{version}, thanks to you!"
  String receiptShipped({required String version});
  /// Wording for `strings.receipt.closed`. In the English text it reads: "📕 Closed. Thank you for telling us."
  String get receiptClosed;
  /// Wording for `strings.receipt.refused`. In the English text it reads: "🙁 Sorry, we couldn't accept that one."
  String get receiptRefused;
  /// Wording for `strings.support.label`. In the English text it reads: "❤️ Support {app}"
  String supportLabel({required String app});
  /// Wording for `tips.sheet.notePlaceholder`. In the English text it reads: "What would you like to tell us?"
  String get tipSheetNotePlaceholder;
  /// Wording for `tips.sheet.emailPlaceholder`. In the English text it reads: "name@example.com"
  String get tipSheetEmailPlaceholder;
  /// Wording for `tips.sheet.removeItem`. In the English text it reads: "Remove {item} from this note"
  String tipSheetRemoveItem({required String item});
  /// Wording for `tips.sheet.githubHint`. In the English text it reads: "Opens GitHub with your note filled in, so you can post it under your own name. Diagnostics and screenshots are never included."
  String get tipSheetGithubHint;
  /// Wording for `tips.sheet.closeLabel`. In the English text it reads: "Close feedback"
  String get tipSheetCloseLabel;
  /// Wording for `tips.receipt.openIssue`. In the English text it reads: "Open the issue on GitHub"
  String get tipReceiptOpenIssue;
  /// Wording for `tips.support.opensInBrowser`. In the English text it reads: "Opens a page in your browser where you can support {app}."
  String tipSupportOpensInBrowser({required String app});
}

/// The wording for the en-GB locale.
final class AudimusStringsEn implements AudimusStrings {
  /// Creates the en-GB wording.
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
  String get sheetShareSummary => '📋 We receive your note, the app name, version and build, your device type and system version, a random id for this install, and the version of this kit. After a crash we also receive the error and its stack trace. If your note is public, only the note, the app name and version, your device type and the item you are writing about go into the public issue. Everything else stays private, and a crash report is private all through.';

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
  String get sheetSavedNotConfigured => '✅ Saved on this device. Sending isn\'t set up in this build.';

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
  String get receiptClosed => '📕 Closed. Thank you for telling us.';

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
