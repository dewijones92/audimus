package audimus.generated

/**
 * The wording a feedback sheet shows. Every member is one string of the contract, and a placeholder in a string is a named parameter.
 */
interface AudimusStrings {
    /**
     * Wording for `strings.sheet.title`. In the English text it reads: "💬 Share your thoughts about {app}"
     */
    fun sheetTitle(app: String): String
    /**
     * Wording for `strings.sheet.intro`. In the English text it reads: "🙌 Tell us what's working, what isn't, or what you'd love to see."
     */
    val sheetIntro: String
    /**
     * Wording for `strings.sheet.noteLabel`. In the English text it reads: "✏️ Your note"
     */
    val sheetNoteLabel: String
    /**
     * Wording for `strings.sheet.publicNotice`. In the English text it reads: "🌍 Your note is posted as a public issue on GitHub so everyone can see it, add ideas and follow along. Please leave out anything private."
     */
    val sheetPublicNotice: String
    /**
     * Wording for `strings.sheet.shareSummary`. In the English text it reads: "📋 We receive your note, the app name, version and build, your device type and system version, a random id for this install, and the version of this kit. After a crash we also receive the error and its stack trace. If your note is public, only the note, the app name and version, your device type and the item you are writing about go into the public issue. Everything else stays private, and a crash report is private all through."
     */
    val sheetShareSummary: String
    /**
     * Wording for `strings.sheet.itemChip`. In the English text it reads: "📌 About: {item}"
     */
    fun sheetItemChip(item: String): String
    /**
     * Wording for `strings.sheet.emailLabel`. In the English text it reads: "📧 Reply email (optional)"
     */
    val sheetEmailLabel: String
    /**
     * Wording for `strings.sheet.emailPrivate`. In the English text it reads: "🔒 Only used if we need to ask you something. It is never put in the public issue."
     */
    val sheetEmailPrivate: String
    /**
     * Wording for `strings.sheet.emailInvalid`. In the English text it reads: "⚠️ That email address doesn't look quite right."
     */
    val sheetEmailInvalid: String
    /**
     * Wording for `strings.sheet.tickDiagnostics`. In the English text it reads: "🧰 Include diagnostics to help us fix this"
     */
    val sheetTickDiagnostics: String
    /**
     * Wording for `strings.sheet.tickScreenshot`. In the English text it reads: "📷 Attach a screenshot"
     */
    val sheetTickScreenshot: String
    /**
     * Wording for `strings.sheet.attachmentsPrivate`. In the English text it reads: "🔒 Diagnostics and screenshots stay private. They are never put in the public issue."
     */
    val sheetAttachmentsPrivate: String
    /**
     * Wording for `strings.sheet.githubLink`. In the English text it reads: "🐙 Post with my own GitHub account"
     */
    val sheetGithubLink: String
    /**
     * Wording for `strings.sheet.keepPrivate`. In the English text it reads: "🔒 Keep this one private"
     */
    val sheetKeepPrivate: String
    /**
     * Wording for `strings.sheet.send`. In the English text it reads: "📤 Send"
     */
    val sheetSend: String
    /**
     * Wording for `strings.sheet.cancel`. In the English text it reads: "↩️ Not now"
     */
    val sheetCancel: String
    /**
     * Wording for `strings.sheet.noteTooLong`. In the English text it reads: "⚠️ That's a little long. Please keep it under {max} characters."
     */
    fun sheetNoteTooLong(max: Int): String
    /**
     * Wording for `strings.sheet.saved`. In the English text it reads: "✅ Saved, sending…"
     */
    val sheetSaved: String
    /**
     * Wording for `strings.sheet.savedOffline`. In the English text it reads: "✅ Saved on this device. It will send when there's signal."
     */
    val sheetSavedOffline: String
    /**
     * Wording for `strings.sheet.savedNotConfigured`. In the English text it reads: "✅ Saved on this device. Sending isn't set up in this build."
     */
    val sheetSavedNotConfigured: String
    /**
     * Wording for `strings.sheet.saveFailed`. In the English text it reads: "⚠️ We couldn't save that. Please try again."
     */
    val sheetSaveFailed: String
    /**
     * Wording for `strings.sheet.thanks`. In the English text it reads: "🙏 Thank you, this helps everyone."
     */
    val sheetThanks: String
    /**
     * Wording for `strings.crash.title`. In the English text it reads: "💥 {app} stopped unexpectedly"
     */
    fun crashTitle(app: String): String
    /**
     * Wording for `strings.crash.intro`. In the English text it reads: "🙏 Sorry about that! A few words about what you were doing would help us fix it."
     */
    val crashIntro: String
    /**
     * Wording for `strings.crash.prefill`. In the English text it reads: "💥 {app} stopped while I was… ({errorType})"
     */
    fun crashPrefill(app: String, errorType: String): String
    /**
     * Wording for `strings.askOnce.question`. In the English text it reads: "🙌 Send crash reports automatically to help fix bugs?"
     */
    val askOnceQuestion: String
    /**
     * Wording for `strings.askOnce.detail`. In the English text it reads: "🔒 Reports stay private and only hold technical details, such as the error and the app version. You can change this any time in Settings."
     */
    val askOnceDetail: String
    /**
     * Wording for `strings.askOnce.yes`. In the English text it reads: "✅ Yes, always"
     */
    val askOnceYes: String
    /**
     * Wording for `strings.askOnce.no`. In the English text it reads: "🙅 No thanks"
     */
    val askOnceNo: String
    /**
     * Wording for `strings.askOnce.thanksYes`. In the English text it reads: "🎉 Thank you, that really helps."
     */
    val askOnceThanksYes: String
    /**
     * Wording for `strings.askOnce.thanksNo`. In the English text it reads: "👍 No problem, we won't send anything."
     */
    val askOnceThanksNo: String
    /**
     * Wording for `strings.askOnce.settingsLabel`. In the English text it reads: "🛟 Send crash reports automatically"
     */
    val askOnceSettingsLabel: String
    /**
     * Wording for `strings.askOnce.settingsOn`. In the English text it reads: "✅ On"
     */
    val askOnceSettingsOn: String
    /**
     * Wording for `strings.askOnce.settingsOff`. In the English text it reads: "⚪ Off"
     */
    val askOnceSettingsOff: String
    /**
     * Wording for `strings.outbox.waiting`. In the English text it reads: "📤 {count} waiting"
     */
    fun outboxWaiting(count: Int): String
    /**
     * Wording for `strings.outbox.waitingLong`. In the English text it reads: "📤 {count} waiting, will send when there's signal"
     */
    fun outboxWaitingLong(count: Int): String
    /**
     * Wording for `strings.outbox.sending`. In the English text it reads: "⏳ Sending…"
     */
    val outboxSending: String
    /**
     * Wording for `strings.outbox.allSent`. In the English text it reads: "✅ All sent, thank you!"
     */
    val outboxAllSent: String
    /**
     * Wording for `strings.receipt.listTitle`. In the English text it reads: "📬 My feedback"
     */
    val receiptListTitle: String
    /**
     * Wording for `strings.receipt.empty`. In the English text it reads: "📭 You haven't sent any feedback yet."
     */
    val receiptEmpty: String
    /**
     * Wording for `strings.receipt.waiting`. In the English text it reads: "📤 Waiting to send"
     */
    val receiptWaiting: String
    /**
     * Wording for `strings.receipt.checking`. In the English text it reads: "⏳ Having a quick check first"
     */
    val receiptChecking: String
    /**
     * Wording for `strings.receipt.live`. In the English text it reads: "✅ Posted! 🎉 Follow it here"
     */
    val receiptLive: String
    /**
     * Wording for `strings.receipt.shipped`. In the English text it reads: "🚀 Shipped in v{version}, thanks to you!"
     */
    fun receiptShipped(version: String): String
    /**
     * Wording for `strings.receipt.closed`. In the English text it reads: "📕 Closed. Thank you for telling us."
     */
    val receiptClosed: String
    /**
     * Wording for `strings.receipt.refused`. In the English text it reads: "🙁 Sorry, we couldn't accept that one."
     */
    val receiptRefused: String
    /**
     * Wording for `strings.support.label`. In the English text it reads: "❤️ Support {app}"
     */
    fun supportLabel(app: String): String
    /**
     * Wording for `tips.sheet.notePlaceholder`. In the English text it reads: "What would you like to tell us?"
     */
    val tipSheetNotePlaceholder: String
    /**
     * Wording for `tips.sheet.emailPlaceholder`. In the English text it reads: "name@example.com"
     */
    val tipSheetEmailPlaceholder: String
    /**
     * Wording for `tips.sheet.removeItem`. In the English text it reads: "Remove {item} from this note"
     */
    fun tipSheetRemoveItem(item: String): String
    /**
     * Wording for `tips.sheet.githubHint`. In the English text it reads: "Opens GitHub with your note filled in, so you can post it under your own name. Diagnostics and screenshots are never included."
     */
    val tipSheetGithubHint: String
    /**
     * Wording for `tips.sheet.closeLabel`. In the English text it reads: "Close feedback"
     */
    val tipSheetCloseLabel: String
    /**
     * Wording for `tips.receipt.openIssue`. In the English text it reads: "Open the issue on GitHub"
     */
    val tipReceiptOpenIssue: String
    /**
     * Wording for `tips.support.opensInBrowser`. In the English text it reads: "Opens a page in your browser where you can support {app}."
     */
    fun tipSupportOpensInBrowser(app: String): String
}

/**
 * The wording for the en-GB locale.
 */
object AudimusStringsEn : AudimusStrings {
    override fun sheetTitle(app: String): String = "💬 Share your thoughts about ${app}"
    override val sheetIntro: String = "🙌 Tell us what's working, what isn't, or what you'd love to see."
    override val sheetNoteLabel: String = "✏️ Your note"
    override val sheetPublicNotice: String = "🌍 Your note is posted as a public issue on GitHub so everyone can see it, add ideas and follow along. Please leave out anything private."
    override val sheetShareSummary: String = "📋 We receive your note, the app name, version and build, your device type and system version, a random id for this install, and the version of this kit. After a crash we also receive the error and its stack trace. If your note is public, only the note, the app name and version, your device type and the item you are writing about go into the public issue. Everything else stays private, and a crash report is private all through."
    override fun sheetItemChip(item: String): String = "📌 About: ${item}"
    override val sheetEmailLabel: String = "📧 Reply email (optional)"
    override val sheetEmailPrivate: String = "🔒 Only used if we need to ask you something. It is never put in the public issue."
    override val sheetEmailInvalid: String = "⚠️ That email address doesn't look quite right."
    override val sheetTickDiagnostics: String = "🧰 Include diagnostics to help us fix this"
    override val sheetTickScreenshot: String = "📷 Attach a screenshot"
    override val sheetAttachmentsPrivate: String = "🔒 Diagnostics and screenshots stay private. They are never put in the public issue."
    override val sheetGithubLink: String = "🐙 Post with my own GitHub account"
    override val sheetKeepPrivate: String = "🔒 Keep this one private"
    override val sheetSend: String = "📤 Send"
    override val sheetCancel: String = "↩️ Not now"
    override fun sheetNoteTooLong(max: Int): String = "⚠️ That's a little long. Please keep it under ${max} characters."
    override val sheetSaved: String = "✅ Saved, sending…"
    override val sheetSavedOffline: String = "✅ Saved on this device. It will send when there's signal."
    override val sheetSavedNotConfigured: String = "✅ Saved on this device. Sending isn't set up in this build."
    override val sheetSaveFailed: String = "⚠️ We couldn't save that. Please try again."
    override val sheetThanks: String = "🙏 Thank you, this helps everyone."
    override fun crashTitle(app: String): String = "💥 ${app} stopped unexpectedly"
    override val crashIntro: String = "🙏 Sorry about that! A few words about what you were doing would help us fix it."
    override fun crashPrefill(app: String, errorType: String): String = "💥 ${app} stopped while I was… (${errorType})"
    override val askOnceQuestion: String = "🙌 Send crash reports automatically to help fix bugs?"
    override val askOnceDetail: String = "🔒 Reports stay private and only hold technical details, such as the error and the app version. You can change this any time in Settings."
    override val askOnceYes: String = "✅ Yes, always"
    override val askOnceNo: String = "🙅 No thanks"
    override val askOnceThanksYes: String = "🎉 Thank you, that really helps."
    override val askOnceThanksNo: String = "👍 No problem, we won't send anything."
    override val askOnceSettingsLabel: String = "🛟 Send crash reports automatically"
    override val askOnceSettingsOn: String = "✅ On"
    override val askOnceSettingsOff: String = "⚪ Off"
    override fun outboxWaiting(count: Int): String = "📤 ${count} waiting"
    override fun outboxWaitingLong(count: Int): String = "📤 ${count} waiting, will send when there's signal"
    override val outboxSending: String = "⏳ Sending…"
    override val outboxAllSent: String = "✅ All sent, thank you!"
    override val receiptListTitle: String = "📬 My feedback"
    override val receiptEmpty: String = "📭 You haven't sent any feedback yet."
    override val receiptWaiting: String = "📤 Waiting to send"
    override val receiptChecking: String = "⏳ Having a quick check first"
    override val receiptLive: String = "✅ Posted! 🎉 Follow it here"
    override fun receiptShipped(version: String): String = "🚀 Shipped in v${version}, thanks to you!"
    override val receiptClosed: String = "📕 Closed. Thank you for telling us."
    override val receiptRefused: String = "🙁 Sorry, we couldn't accept that one."
    override fun supportLabel(app: String): String = "❤️ Support ${app}"
    override val tipSheetNotePlaceholder: String = "What would you like to tell us?"
    override val tipSheetEmailPlaceholder: String = "name@example.com"
    override fun tipSheetRemoveItem(item: String): String = "Remove ${item} from this note"
    override val tipSheetGithubHint: String = "Opens GitHub with your note filled in, so you can post it under your own name. Diagnostics and screenshots are never included."
    override val tipSheetCloseLabel: String = "Close feedback"
    override val tipReceiptOpenIssue: String = "Open the issue on GitHub"
    override fun tipSupportOpensInBrowser(app: String): String = "Opens a page in your browser where you can support ${app}."
}
