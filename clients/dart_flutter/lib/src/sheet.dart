import 'dart:async';

import 'package:audimus/audimus.dart';
import 'package:flutter/material.dart';

import 'presentation.dart';
import 'runtime.dart';

abstract final class AudimusKeys {
  static const note = Key('audimus-note');
  static const email = Key('audimus-email');
  static const tickDiagnostics = Key('audimus-tick-diagnostics');
  static const tickScreenshot = Key('audimus-tick-screenshot');
  static const tickKeepPrivate = Key('audimus-tick-keep-private');
  static const send = Key('audimus-send');
  static const notNow = Key('audimus-not-now');
  static const close = Key('audimus-close');
  static const github = Key('audimus-github');
  static const itemChip = Key('audimus-item-chip');
  static const removeItem = Key('audimus-remove-item');
  static const askYes = Key('audimus-ask-yes');
  static const askNo = Key('audimus-ask-no');
  static const saveError = Key('audimus-save-error');
}

String audimusItemName(ReportItem item) =>
    item.title ?? item.id ?? item.kind ?? '';

Future<void> showAudimusSheet(
  BuildContext context,
  AudimusRuntime runtime, {
  EntryPoint entryPoint = EntryPoint.menu,
  ReportItem? item,
  CrashInfo? crash,
  String? route,
  AudimusPresentation presentation = const AudimusPresentation(),
  AudimusUrlOpener? openUrl,
}) async {
  if (runtime.sheetOpen) {
    return;
  }
  runtime.sheetOpen = true;
  var presented = false;
  try {
    final screenshot = await runtime.screenshot();
    final state = await runtime.client.openSheet(
      entryPoint: entryPoint,
      item: item,
      crash: crash == null ? null : CrashInfo(errorType: crash.errorType),
    );
    final askOnce =
        crash != null && await runtime.client.shouldAskCrashQuestion();
    if (!context.mounted) {
      return;
    }
    final shownRoute = route ?? runtime.routeOf?.call(context);
    presented = true;
    await presentation.sheet(
      context,
      (sheetContext) => AudimusSheet(
        runtime: runtime,
        initial: state,
        presentation: presentation,
        screenshot: screenshot,
        crashDetail: crash,
        askOnce: askOnce,
        route: shownRoute,
        openUrl: openUrl ?? runtime.openUrl,
      ),
    );
  } finally {
    runtime.sheetOpen = false;
    if (crash != null && presented) {
      await runtime.resolveCrashPrompt(crash);
    }
  }
}

class AudimusSheet extends StatefulWidget {
  const AudimusSheet({
    super.key,
    required this.runtime,
    required this.initial,
    this.presentation = const AudimusPresentation(),
    this.screenshot,
    this.crashDetail,
    this.askOnce = false,
    this.route,
    this.openUrl,
  });

  final AudimusRuntime runtime;
  final SheetState initial;
  final AudimusPresentation presentation;
  final ScreenshotPart? screenshot;
  final CrashInfo? crashDetail;
  final bool askOnce;
  final String? route;
  final AudimusUrlOpener? openUrl;

  @override
  State<AudimusSheet> createState() => _AudimusSheetState();
}

class _AudimusSheetState extends State<AudimusSheet> {
  late SheetState _state = widget.initial;
  late final TextEditingController _note = TextEditingController(
    text: widget.initial.note,
  );
  final TextEditingController _email = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  bool _emailTouched = false;
  bool _busy = false;
  bool _answeringAsk = false;
  bool _crashSent = false;
  String? _saveError;
  String? _outcome;
  String? _askOutcome;

  AudimusStrings get _s => widget.runtime.client.strings;

  AudimusPresentation get _p => widget.presentation;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus && _email.text.isNotEmpty && !_emailTouched) {
        setState(() => _emailTouched = true);
      }
    });
    if (widget.openUrl == null) {
      widget.runtime.client.log.add(
        'github link hidden: no url opener was given',
      );
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _email.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_state.canSend || _busy || _crashSent) {
      return;
    }
    setState(() {
      _busy = true;
      _saveError = null;
    });
    final SubmitResult saved;
    try {
      saved = await widget.runtime.submit(
        _state,
        screenshot: widget.screenshot,
        crash: widget.crashDetail,
        route: widget.route,
      );
    } on Object catch (error) {
      widget.runtime.client.log.add('sheet save failed: ${error.runtimeType}');
      if (mounted) {
        setState(() {
          _busy = false;
          _saveError =
              error is SaveFailedException ? error.message : _s.sheetSaveFailed;
        });
      }
      return;
    }
    final drained = widget.runtime.drain(DrainTrigger.afterSend);
    if (mounted) {
      setState(() {
        _busy = false;
        _outcome = _s.sheetSaved;
      });
    }
    final result = await drained;
    final message = await _outcomeAfter(saved, result);
    if (!mounted) {
      return;
    }
    setState(() => _outcome = message);
  }

  Future<String> _outcomeAfter(SubmitResult saved, DrainResult? result) async {
    if (result == null) {
      return _s.sheetSavedOffline;
    }
    final client = widget.runtime.client;
    try {
      for (final receipt in await client.receipts()) {
        if (receipt.key == saved.key && receipt.state == ReceiptState.refused) {
          return client.receiptText(receipt);
        }
      }
      return (await client.afterSubmit(saved, result)).message;
    } on Object catch (error) {
      client.log.add('sheet outcome not read: ${error.runtimeType}');
      return _s.sheetSaved;
    }
  }

  Future<void> _answerAsk(CrashChoice choice) async {
    if (_answeringAsk || _askOutcome != null) {
      return;
    }
    setState(() => _answeringAsk = true);
    await widget.runtime.answerCrashQuestion(choice, crash: widget.crashDetail);
    if (!mounted) {
      return;
    }
    setState(() {
      _answeringAsk = false;
      _crashSent = choice == CrashChoice.always && widget.crashDetail != null;
      _askOutcome =
          choice == CrashChoice.always
              ? _s.askOnceThanksYes
              : _s.askOnceThanksNo;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: _outcome == null ? _form(context) : _saved(context),
    );
  }

  Widget _closeButton() => Align(
    alignment: Alignment.centerRight,
    child: IconButton(
      key: AudimusKeys.close,
      tooltip: _s.tipSheetCloseLabel,
      icon: const Icon(Icons.close_rounded),
      onPressed: () => Navigator.of(context).pop(),
    ),
  );

  Widget _saved(BuildContext context) {
    final outcome = splitLeadingEmoji(_outcome!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _closeButton(),
        _p.header(
          context,
          emoji: outcome.emoji,
          title: outcome.text,
          tone: AudimusTone.primary,
        ),
      ],
    );
  }

  Widget _form(BuildContext context) {
    final state = _state;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final crash = state.crash;
    final item = state.item;
    final githubUrl = widget.openUrl == null ? null : state.githubUrl();
    final heading = splitLeadingEmoji(state.heading(_s));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _p.header(
          context,
          emoji: heading.emoji,
          title: heading.text,
          subtitle: crash == null ? _s.sheetIntro : _s.crashIntro,
          tone: crash == null ? AudimusTone.primary : AudimusTone.caution,
        ),
        const SizedBox(height: 16),
        if (widget.askOnce) ...[_askCard(context), const SizedBox(height: 16)],
        if (item != null) ...[
          KeyedSubtree(
            key: AudimusKeys.itemChip,
            child: _p.card(
              context,
              tone: AudimusTone.primary,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _s.sheetItemChip(item: audimusItemName(item)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    key: AudimusKeys.removeItem,
                    tooltip: _s.tipSheetRemoveItem(item: audimusItemName(item)),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed:
                        () => setState(() => _state = state.removeItem()),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          key: AudimusKeys.note,
          controller: _note,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: _s.sheetNoteLabel,
            hintText: _s.tipSheetNotePlaceholder,
            alignLabelWithHint: true,
            errorText:
                state.noteTooLong
                    ? _s.sheetNoteTooLong(max: SchemaLimits.reportNoteMaxLength)
                    : null,
            errorMaxLines: 3,
          ),
          onChanged: (value) => setState(() => _state = _state.withNote(value)),
        ),
        const SizedBox(height: 12),
        if (state.publicNoticeRequired) ...[
          Text(_s.sheetPublicNotice, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
        ],
        Text(
          _s.sheetShareSummary,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        if (githubUrl != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Tooltip(
              message: _s.tipSheetGithubHint,
              child: TextButton(
                key: AudimusKeys.github,
                onPressed:
                    () => unawaited(widget.openUrl!(Uri.parse(githubUrl))),
                child: Text(_s.sheetGithubLink),
              ),
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          key: AudimusKeys.email,
          controller: _email,
          focusNode: _emailFocus,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: _s.sheetEmailLabel,
            hintText: _s.tipSheetEmailPlaceholder,
            helperText: _s.sheetEmailPrivate,
            helperMaxLines: 3,
            errorText:
                _emailTouched && !state.emailValid
                    ? _s.sheetEmailInvalid
                    : null,
            errorMaxLines: 3,
          ),
          onChanged:
              (value) => setState(() => _state = _state.withEmail(value)),
        ),
        const SizedBox(height: 8),
        _tick(
          AudimusKeys.tickDiagnostics,
          _s.sheetTickDiagnostics,
          state.includeDiagnostics,
          (value) => _state = _state.withDiagnostics(value),
        ),
        if (widget.screenshot != null)
          _tick(
            AudimusKeys.tickScreenshot,
            _s.sheetTickScreenshot,
            state.includeScreenshot,
            (value) => _state = _state.withScreenshot(value),
          ),
        if (state.keepPrivateVisible)
          _tick(
            AudimusKeys.tickKeepPrivate,
            _s.sheetKeepPrivate,
            state.keepPrivateTicked,
            (value) => _state = _state.withKeepPrivate(value),
          ),
        Text(
          _s.sheetAttachmentsPrivate,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 16),
        if (_saveError case final message?) ...[
          Text(
            message,
            key: AudimusKeys.saveError,
            style: TextStyle(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
        ],
        KeyedSubtree(
          key: AudimusKeys.send,
          child: _p.button(
            context,
            label: _s.sheetSend,
            tone: AudimusTone.primary,
            onPressed: state.canSend && !_busy && !_crashSent ? _send : null,
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          key: AudimusKeys.notNow,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_s.sheetCancel),
        ),
      ],
    );
  }

  Widget _tick(
    Key key,
    String label,
    bool value,
    SheetState Function(bool value) change,
  ) => CheckboxListTile(
    key: key,
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    value: value,
    title: Text(label),
    onChanged: (next) => setState(() => _state = change(next ?? false)),
  );

  Widget _askCard(BuildContext context) {
    final outcome = _askOutcome;
    final text = Theme.of(context).textTheme;
    return _p.card(
      context,
      tone: AudimusTone.caution,
      child:
          outcome != null
              ? Text(outcome, style: text.bodyMedium)
              : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_s.askOnceQuestion, style: text.titleMedium),
                  const SizedBox(height: 6),
                  Text(_s.askOnceDetail, style: text.bodySmall),
                  const SizedBox(height: 12),
                  KeyedSubtree(
                    key: AudimusKeys.askYes,
                    child: _p.button(
                      context,
                      label: _s.askOnceYes,
                      tone: AudimusTone.primary,
                      onPressed:
                          () => unawaited(_answerAsk(CrashChoice.always)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  KeyedSubtree(
                    key: AudimusKeys.askNo,
                    child: _p.button(
                      context,
                      label: _s.askOnceNo,
                      tone: AudimusTone.neutral,
                      onPressed: () => unawaited(_answerAsk(CrashChoice.never)),
                    ),
                  ),
                ],
              ),
    );
  }
}
