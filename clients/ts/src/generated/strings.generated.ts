/**
 * The wording a feedback sheet shows. Every member is one string of the contract, and a placeholder in a string is a named value.
 */
export interface AudimusStrings {
  /**
   * Wording for `strings.sheet.title`. In the English text it reads: "💬 Share your thoughts about {app}"
   */
  sheetTitle(values: { app: string }): string;
  /**
   * Wording for `strings.sheet.intro`. In the English text it reads: "🙌 Tell us what's working, what isn't, or what you'd love to see."
   */
  readonly sheetIntro: string;
  /**
   * Wording for `strings.sheet.noteLabel`. In the English text it reads: "✏️ Your note"
   */
  readonly sheetNoteLabel: string;
  /**
   * Wording for `strings.sheet.publicNotice`. In the English text it reads: "🌍 Your note is posted as a public issue on GitHub so everyone can see it, add ideas and follow along. Please leave out anything private."
   */
  readonly sheetPublicNotice: string;
  /**
   * Wording for `strings.sheet.shareSummary`. In the English text it reads: "📋 We receive your note, the app name, version and build, your device type and system version, a random id for this install, and the version of this kit. After a crash we also receive the error and its stack trace. If your note is public, only the note, the app name and version, your device type and the item you are writing about go into the public issue. Everything else stays private, and a crash report is private all through."
   */
  readonly sheetShareSummary: string;
  /**
   * Wording for `strings.sheet.itemChip`. In the English text it reads: "📌 About: {item}"
   */
  sheetItemChip(values: { item: string }): string;
  /**
   * Wording for `strings.sheet.emailLabel`. In the English text it reads: "📧 Reply email (optional)"
   */
  readonly sheetEmailLabel: string;
  /**
   * Wording for `strings.sheet.emailPrivate`. In the English text it reads: "🔒 Only used if we need to ask you something. It is never put in the public issue."
   */
  readonly sheetEmailPrivate: string;
  /**
   * Wording for `strings.sheet.emailInvalid`. In the English text it reads: "⚠️ That email address doesn't look quite right."
   */
  readonly sheetEmailInvalid: string;
  /**
   * Wording for `strings.sheet.tickDiagnostics`. In the English text it reads: "🧰 Include diagnostics to help us fix this"
   */
  readonly sheetTickDiagnostics: string;
  /**
   * Wording for `strings.sheet.tickScreenshot`. In the English text it reads: "📷 Attach a screenshot"
   */
  readonly sheetTickScreenshot: string;
  /**
   * Wording for `strings.sheet.attachmentsPrivate`. In the English text it reads: "🔒 Diagnostics and screenshots stay private. They are never put in the public issue."
   */
  readonly sheetAttachmentsPrivate: string;
  /**
   * Wording for `strings.sheet.githubLink`. In the English text it reads: "🐙 Post with my own GitHub account"
   */
  readonly sheetGithubLink: string;
  /**
   * Wording for `strings.sheet.keepPrivate`. In the English text it reads: "🔒 Keep this one private"
   */
  readonly sheetKeepPrivate: string;
  /**
   * Wording for `strings.sheet.send`. In the English text it reads: "📤 Send"
   */
  readonly sheetSend: string;
  /**
   * Wording for `strings.sheet.cancel`. In the English text it reads: "↩️ Not now"
   */
  readonly sheetCancel: string;
  /**
   * Wording for `strings.sheet.noteTooLong`. In the English text it reads: "⚠️ That's a little long. Please keep it under {max} characters."
   */
  sheetNoteTooLong(values: { max: number }): string;
  /**
   * Wording for `strings.sheet.saved`. In the English text it reads: "✅ Saved, sending…"
   */
  readonly sheetSaved: string;
  /**
   * Wording for `strings.sheet.savedOffline`. In the English text it reads: "✅ Saved on this device. It will send when there's signal."
   */
  readonly sheetSavedOffline: string;
  /**
   * Wording for `strings.sheet.savedNotConfigured`. In the English text it reads: "✅ Saved on this device. Sending isn't set up in this build."
   */
  readonly sheetSavedNotConfigured: string;
  /**
   * Wording for `strings.sheet.saveFailed`. In the English text it reads: "⚠️ We couldn't save that. Please try again."
   */
  readonly sheetSaveFailed: string;
  /**
   * Wording for `strings.sheet.thanks`. In the English text it reads: "🙏 Thank you, this helps everyone."
   */
  readonly sheetThanks: string;
  /**
   * Wording for `strings.crash.title`. In the English text it reads: "💥 {app} stopped unexpectedly"
   */
  crashTitle(values: { app: string }): string;
  /**
   * Wording for `strings.crash.intro`. In the English text it reads: "🙏 Sorry about that! A few words about what you were doing would help us fix it."
   */
  readonly crashIntro: string;
  /**
   * Wording for `strings.crash.prefill`. In the English text it reads: "💥 {app} stopped while I was… ({errorType})"
   */
  crashPrefill(values: { app: string; errorType: string }): string;
  /**
   * Wording for `strings.askOnce.question`. In the English text it reads: "🙌 Send crash reports automatically to help fix bugs?"
   */
  readonly askOnceQuestion: string;
  /**
   * Wording for `strings.askOnce.detail`. In the English text it reads: "🔒 Reports stay private and only hold technical details, such as the error and the app version. You can change this any time in Settings."
   */
  readonly askOnceDetail: string;
  /**
   * Wording for `strings.askOnce.yes`. In the English text it reads: "✅ Yes, always"
   */
  readonly askOnceYes: string;
  /**
   * Wording for `strings.askOnce.no`. In the English text it reads: "🙅 No thanks"
   */
  readonly askOnceNo: string;
  /**
   * Wording for `strings.askOnce.thanksYes`. In the English text it reads: "🎉 Thank you, that really helps."
   */
  readonly askOnceThanksYes: string;
  /**
   * Wording for `strings.askOnce.thanksNo`. In the English text it reads: "👍 No problem, we won't send anything."
   */
  readonly askOnceThanksNo: string;
  /**
   * Wording for `strings.askOnce.settingsLabel`. In the English text it reads: "🛟 Send crash reports automatically"
   */
  readonly askOnceSettingsLabel: string;
  /**
   * Wording for `strings.askOnce.settingsOn`. In the English text it reads: "✅ On"
   */
  readonly askOnceSettingsOn: string;
  /**
   * Wording for `strings.askOnce.settingsOff`. In the English text it reads: "⚪ Off"
   */
  readonly askOnceSettingsOff: string;
  /**
   * Wording for `strings.outbox.waiting`. In the English text it reads: "📤 {count} waiting"
   */
  outboxWaiting(values: { count: number }): string;
  /**
   * Wording for `strings.outbox.waitingLong`. In the English text it reads: "📤 {count} waiting, will send when there's signal"
   */
  outboxWaitingLong(values: { count: number }): string;
  /**
   * Wording for `strings.outbox.sending`. In the English text it reads: "⏳ Sending…"
   */
  readonly outboxSending: string;
  /**
   * Wording for `strings.outbox.allSent`. In the English text it reads: "✅ All sent, thank you!"
   */
  readonly outboxAllSent: string;
  /**
   * Wording for `strings.receipt.listTitle`. In the English text it reads: "📬 My feedback"
   */
  readonly receiptListTitle: string;
  /**
   * Wording for `strings.receipt.empty`. In the English text it reads: "📭 You haven't sent any feedback yet."
   */
  readonly receiptEmpty: string;
  /**
   * Wording for `strings.receipt.waiting`. In the English text it reads: "📤 Waiting to send"
   */
  readonly receiptWaiting: string;
  /**
   * Wording for `strings.receipt.checking`. In the English text it reads: "⏳ Having a quick check first"
   */
  readonly receiptChecking: string;
  /**
   * Wording for `strings.receipt.live`. In the English text it reads: "✅ Posted! 🎉 Follow it here"
   */
  readonly receiptLive: string;
  /**
   * Wording for `strings.receipt.shipped`. In the English text it reads: "🚀 Shipped in v{version}, thanks to you!"
   */
  receiptShipped(values: { version: string }): string;
  /**
   * Wording for `strings.receipt.closed`. In the English text it reads: "📕 Closed. Thank you for telling us."
   */
  readonly receiptClosed: string;
  /**
   * Wording for `strings.receipt.refused`. In the English text it reads: "🙁 Sorry, we couldn't accept that one."
   */
  readonly receiptRefused: string;
  /**
   * Wording for `strings.support.label`. In the English text it reads: "❤️ Support {app}"
   */
  supportLabel(values: { app: string }): string;
  /**
   * Wording for `tips.sheet.notePlaceholder`. In the English text it reads: "What would you like to tell us?"
   */
  readonly tipSheetNotePlaceholder: string;
  /**
   * Wording for `tips.sheet.emailPlaceholder`. In the English text it reads: "name@example.com"
   */
  readonly tipSheetEmailPlaceholder: string;
  /**
   * Wording for `tips.sheet.removeItem`. In the English text it reads: "Remove {item} from this note"
   */
  tipSheetRemoveItem(values: { item: string }): string;
  /**
   * Wording for `tips.sheet.githubHint`. In the English text it reads: "Opens GitHub with your note filled in, so you can post it under your own name. Diagnostics and screenshots are never included."
   */
  readonly tipSheetGithubHint: string;
  /**
   * Wording for `tips.sheet.closeLabel`. In the English text it reads: "Close feedback"
   */
  readonly tipSheetCloseLabel: string;
  /**
   * Wording for `tips.receipt.openIssue`. In the English text it reads: "Open the issue on GitHub"
   */
  readonly tipReceiptOpenIssue: string;
  /**
   * Wording for `tips.support.opensInBrowser`. In the English text it reads: "Opens a page in your browser where you can support {app}."
   */
  tipSupportOpensInBrowser(values: { app: string }): string;
}

/**
 * The wording for the en-GB locale.
 */
export const audimusStringsEn: AudimusStrings = {
  sheetTitle: ({ app }) => `💬 Share your thoughts about ${app}`,
  sheetIntro: "🙌 Tell us what's working, what isn't, or what you'd love to see.",
  sheetNoteLabel: "✏️ Your note",
  sheetPublicNotice: "🌍 Your note is posted as a public issue on GitHub so everyone can see it, add ideas and follow along. Please leave out anything private.",
  sheetShareSummary: "📋 We receive your note, the app name, version and build, your device type and system version, a random id for this install, and the version of this kit. After a crash we also receive the error and its stack trace. If your note is public, only the note, the app name and version, your device type and the item you are writing about go into the public issue. Everything else stays private, and a crash report is private all through.",
  sheetItemChip: ({ item }) => `📌 About: ${item}`,
  sheetEmailLabel: "📧 Reply email (optional)",
  sheetEmailPrivate: "🔒 Only used if we need to ask you something. It is never put in the public issue.",
  sheetEmailInvalid: "⚠️ That email address doesn't look quite right.",
  sheetTickDiagnostics: "🧰 Include diagnostics to help us fix this",
  sheetTickScreenshot: "📷 Attach a screenshot",
  sheetAttachmentsPrivate: "🔒 Diagnostics and screenshots stay private. They are never put in the public issue.",
  sheetGithubLink: "🐙 Post with my own GitHub account",
  sheetKeepPrivate: "🔒 Keep this one private",
  sheetSend: "📤 Send",
  sheetCancel: "↩️ Not now",
  sheetNoteTooLong: ({ max }) => `⚠️ That's a little long. Please keep it under ${max} characters.`,
  sheetSaved: "✅ Saved, sending…",
  sheetSavedOffline: "✅ Saved on this device. It will send when there's signal.",
  sheetSavedNotConfigured: "✅ Saved on this device. Sending isn't set up in this build.",
  sheetSaveFailed: "⚠️ We couldn't save that. Please try again.",
  sheetThanks: "🙏 Thank you, this helps everyone.",
  crashTitle: ({ app }) => `💥 ${app} stopped unexpectedly`,
  crashIntro: "🙏 Sorry about that! A few words about what you were doing would help us fix it.",
  crashPrefill: ({ app, errorType }) => `💥 ${app} stopped while I was… (${errorType})`,
  askOnceQuestion: "🙌 Send crash reports automatically to help fix bugs?",
  askOnceDetail: "🔒 Reports stay private and only hold technical details, such as the error and the app version. You can change this any time in Settings.",
  askOnceYes: "✅ Yes, always",
  askOnceNo: "🙅 No thanks",
  askOnceThanksYes: "🎉 Thank you, that really helps.",
  askOnceThanksNo: "👍 No problem, we won't send anything.",
  askOnceSettingsLabel: "🛟 Send crash reports automatically",
  askOnceSettingsOn: "✅ On",
  askOnceSettingsOff: "⚪ Off",
  outboxWaiting: ({ count }) => `📤 ${count} waiting`,
  outboxWaitingLong: ({ count }) => `📤 ${count} waiting, will send when there's signal`,
  outboxSending: "⏳ Sending…",
  outboxAllSent: "✅ All sent, thank you!",
  receiptListTitle: "📬 My feedback",
  receiptEmpty: "📭 You haven't sent any feedback yet.",
  receiptWaiting: "📤 Waiting to send",
  receiptChecking: "⏳ Having a quick check first",
  receiptLive: "✅ Posted! 🎉 Follow it here",
  receiptShipped: ({ version }) => `🚀 Shipped in v${version}, thanks to you!`,
  receiptClosed: "📕 Closed. Thank you for telling us.",
  receiptRefused: "🙁 Sorry, we couldn't accept that one.",
  supportLabel: ({ app }) => `❤️ Support ${app}`,
  tipSheetNotePlaceholder: "What would you like to tell us?",
  tipSheetEmailPlaceholder: "name@example.com",
  tipSheetRemoveItem: ({ item }) => `Remove ${item} from this note`,
  tipSheetGithubHint: "Opens GitHub with your note filled in, so you can post it under your own name. Diagnostics and screenshots are never included.",
  tipSheetCloseLabel: "Close feedback",
  tipReceiptOpenIssue: "Open the issue on GitHub",
  tipSupportOpensInBrowser: ({ app }) => `Opens a page in your browser where you can support ${app}.`,
};
