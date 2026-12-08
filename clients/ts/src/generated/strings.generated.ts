export interface AudimusStrings {
  sheetTitle(values: { app: string }): string;
  readonly sheetIntro: string;
  readonly sheetNoteLabel: string;
  readonly sheetPublicNotice: string;
  readonly sheetShareSummary: string;
  sheetItemChip(values: { item: string }): string;
  readonly sheetEmailLabel: string;
  readonly sheetEmailPrivate: string;
  readonly sheetEmailInvalid: string;
  readonly sheetTickDiagnostics: string;
  readonly sheetTickScreenshot: string;
  readonly sheetAttachmentsPrivate: string;
  readonly sheetGithubLink: string;
  readonly sheetKeepPrivate: string;
  readonly sheetSend: string;
  readonly sheetCancel: string;
  sheetNoteTooLong(values: { max: number }): string;
  readonly sheetSaved: string;
  readonly sheetSavedOffline: string;
  readonly sheetSaveFailed: string;
  readonly sheetThanks: string;
  crashTitle(values: { app: string }): string;
  readonly crashIntro: string;
  crashPrefill(values: { app: string; errorType: string }): string;
  readonly askOnceQuestion: string;
  readonly askOnceDetail: string;
  readonly askOnceYes: string;
  readonly askOnceNo: string;
  readonly askOnceThanksYes: string;
  readonly askOnceThanksNo: string;
  readonly askOnceSettingsLabel: string;
  readonly askOnceSettingsOn: string;
  readonly askOnceSettingsOff: string;
  outboxWaiting(values: { count: number }): string;
  outboxWaitingLong(values: { count: number }): string;
  readonly outboxSending: string;
  readonly outboxAllSent: string;
  readonly receiptListTitle: string;
  readonly receiptEmpty: string;
  readonly receiptWaiting: string;
  readonly receiptChecking: string;
  readonly receiptLive: string;
  receiptShipped(values: { version: string }): string;
  readonly receiptRefused: string;
  supportLabel(values: { app: string }): string;
  readonly tipSheetNotePlaceholder: string;
  readonly tipSheetEmailPlaceholder: string;
  tipSheetRemoveItem(values: { item: string }): string;
  readonly tipSheetGithubHint: string;
  readonly tipSheetCloseLabel: string;
  readonly tipReceiptOpenIssue: string;
  tipSupportOpensInBrowser(values: { app: string }): string;
}

export const audimusStringsEn: AudimusStrings = {
  sheetTitle: ({ app }) => `💬 Share your thoughts about ${app}`,
  sheetIntro: "🙌 Tell us what's working, what isn't, or what you'd love to see.",
  sheetNoteLabel: "✏️ Your note",
  sheetPublicNotice: "🌍 Your note is posted as a public issue on GitHub so everyone can see it, add ideas and follow along. Please leave out anything private.",
  sheetShareSummary: "📋 We share your note, the app name and version, and your device type.",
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
