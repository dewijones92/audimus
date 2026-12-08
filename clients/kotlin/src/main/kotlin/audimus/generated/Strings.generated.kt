package audimus.generated

interface AudimusStrings {
    fun sheetTitle(app: String): String
    val sheetIntro: String
    val sheetNoteLabel: String
    val sheetPublicNotice: String
    val sheetShareSummary: String
    fun sheetItemChip(item: String): String
    val sheetEmailLabel: String
    val sheetEmailPrivate: String
    val sheetEmailInvalid: String
    val sheetTickDiagnostics: String
    val sheetTickScreenshot: String
    val sheetAttachmentsPrivate: String
    val sheetGithubLink: String
    val sheetKeepPrivate: String
    val sheetSend: String
    val sheetCancel: String
    fun sheetNoteTooLong(max: Int): String
    val sheetSaved: String
    val sheetSavedOffline: String
    val sheetSaveFailed: String
    val sheetThanks: String
    fun crashTitle(app: String): String
    val crashIntro: String
    fun crashPrefill(app: String, errorType: String): String
    val askOnceQuestion: String
    val askOnceDetail: String
    val askOnceYes: String
    val askOnceNo: String
    val askOnceThanksYes: String
    val askOnceThanksNo: String
    val askOnceSettingsLabel: String
    val askOnceSettingsOn: String
    val askOnceSettingsOff: String
    fun outboxWaiting(count: Int): String
    fun outboxWaitingLong(count: Int): String
    val outboxSending: String
    val outboxAllSent: String
    val receiptListTitle: String
    val receiptEmpty: String
    val receiptWaiting: String
    val receiptChecking: String
    val receiptLive: String
    fun receiptShipped(version: String): String
    val receiptRefused: String
    fun supportLabel(app: String): String
    val tipSheetNotePlaceholder: String
    val tipSheetEmailPlaceholder: String
    fun tipSheetRemoveItem(item: String): String
    val tipSheetGithubHint: String
    val tipSheetCloseLabel: String
    val tipReceiptOpenIssue: String
    fun tipSupportOpensInBrowser(app: String): String
}

object AudimusStringsEn : AudimusStrings {
    override fun sheetTitle(app: String): String = "💬 Share your thoughts about ${app}"
    override val sheetIntro: String = "🙌 Tell us what's working, what isn't, or what you'd love to see."
    override val sheetNoteLabel: String = "✏️ Your note"
    override val sheetPublicNotice: String = "🌍 Your note is posted as a public issue on GitHub so everyone can see it, add ideas and follow along. Please leave out anything private."
    override val sheetShareSummary: String = "📋 We share your note, the app name and version, and your device type."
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
