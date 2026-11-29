// SPDX-License-Identifier: GPL-3.0-only
// The weekly review sheet (R-WR-06): pick the week, copy the prompt for an AI (or share it as a file), paste its
// reply (or load it from a file), look it over and save it. Past reviews open read-only. The review's texts are the
// AI's, the suggestion titles and reasons the coach's checks', in English.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../screens/plan_import_sheet.dart' show pickTextFile;
import '../../services/file_share.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/glass.dart';
import '../../widgets/liquid_notch.dart';
import '../../widgets/ui_kit.dart';
import '../model/coach_recovery.dart';
import '../review/review_store.dart';
import 'recovery_sheets.dart' show coachSheet, coachSheetLabel;

/// Opens the weekly review sheet.
Future<void> coachShowWeeklyReviewSheet(BuildContext context) => showAppSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const _WeeklyReviewSheet(),
    );

/// "16 Nov – 22 Nov".
String coachReviewRangeLabel(DateTime from, DateTime to) => t.weeklyReviewRange(t.shortDate(from), t.shortDate(to));

String _rangeOf(CoachWeeklyReview r) =>
    coachReviewRangeLabel(DateTime.parse(r.weekStart), DateTime.parse(r.weekEnd));

class _WeeklyReviewSheet extends StatefulWidget {
  const _WeeklyReviewSheet();

  @override
  State<_WeeklyReviewSheet> createState() => _WeeklyReviewSheetState();
}

class _WeeklyReviewSheetState extends State<_WeeklyReviewSheet> {
  final _answer = TextEditingController();
  bool _last7 = false;
  int _step = 0;
  CoachReviewReply? _reply;
  List<CoachCheckedSuggestion> _checked = const [];
  CoachWeeklyReview? _past;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  String get _range {
    final w = fit.coachReviewWeek(last7: _last7);
    return coachReviewRangeLabel(w.from, w.to);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: fit.coachReviewPrompt(last7: _last7)));
    if (!mounted) return;
    HapticFeedback.lightImpact();
    showNotchToast(context, t.mealAiCopied,
        subtitle: t.mealAiCopiedHint, icon: PhosphorIconsFill.copy, accent: context.gc.sage);
    setState(() => _step = 1);
  }

  Future<void> _share() async {
    try {
      await shareFile('gympro-weekly-review.txt', utf8Bytes(fit.coachReviewPrompt(last7: _last7)),
          mime: 'text/plain', subject: t.weeklyReviewTitle);
    } catch (_) {}
    if (mounted) setState(() => _step = 1);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.trim().isEmpty || !mounted) return;
    _answer.text = text;
    _read();
  }

  Future<void> _file() async {
    final text = await pickTextFile();
    if (text == null || !mounted) return;
    _answer.text = text;
    _read();
  }

  void _read() {
    if (_answer.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    final reply = fit.coachReadReview(_answer.text);
    HapticFeedback.selectionClick();
    setState(() {
      _reply = reply;
      _checked = reply.ok ? fit.coachCheckReview(reply) : const [];
    });
  }

  Future<void> _copyFix() async {
    await Clipboard.setData(const ClipboardData(text: coachReviewRetrySentence));
    if (!mounted) return;
    showNotchToast(context, t.copiedDone, icon: PhosphorIconsFill.copy, accent: context.gc.sage);
  }

  Future<void> _save() async {
    final reply = _reply;
    if (reply == null || !reply.ok) return;
    if (fit.coachHasReview(last7: _last7)) {
      final ok = await askConfirm(context,
          title: t.weeklyReviewReplace,
          body: t.weeklyReviewReplaceBody(_range),
          confirmLabel: t.weeklyReviewReplaceAction);
      if (!ok || !mounted) return;
    }
    fit.coachSaveReview(reply, last7: _last7);
    HapticFeedback.lightImpact();
    final host = Navigator.of(context, rootNavigator: true).context;
    final sage = context.gc.sage;
    Navigator.of(context).pop();
    if (host.mounted) showNotchToast(host, t.weeklyReviewSaved, icon: PhosphorIconsFill.checkCircle, accent: sage);
  }

  @override
  Widget build(BuildContext context) {
    final past = _past;
    if (past != null) {
      return coachSheet(context, [
        SheetTitle(t.weeklyReviewTitle, subtitle: _rangeOf(past)),
        const SizedBox(height: 14),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _chip(context.gc, PhosphorIconsRegular.caretLeft, sentenceCase(t.back), () => setState(() => _past = null)),
        ),
        const SizedBox(height: 8),
        ..._texts(context, past.summary, past.wentWell, past.improve, past.nextWeek),
        ..._pastSuggestions(context, past),
      ]);
    }
    return coachSheet(context, [
      SheetTitle(t.weeklyReviewTitle, subtitle: _range),
      const SizedBox(height: 16),
      Center(
        child: SegToggle([
          SegOption('1 · ${t.mealAiStepAsk}', _step == 0, () => setState(() => _step = 0)),
          SegOption('2 · ${t.mealAiStepPaste}', _step == 1, () => setState(() => _step = 1)),
        ], hPad: 18, vPad: 9, fontSize: 13),
      ),
      const SizedBox(height: 18),
      ...(_step == 0 ? _askPage(context) : _pastePage(context)),
    ]);
  }

  List<Widget> _askPage(BuildContext context) {
    final gc = context.gc;
    final reviews = fit.coachReviews;
    return [
      Center(
        child: SegToggle([
          SegOption(t.weeklyReviewLastWeek, !_last7, () => setState(() => _last7 = false)),
          SegOption(t.weeklyReviewLast7, _last7, () => setState(() => _last7 = true)),
        ], hPad: 14, vPad: 8, fontSize: 12.5),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(PhosphorIconsRegular.lockSimple, size: 16, color: gc.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(t.weeklyReviewPrivacy,
                style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4)),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      PrimaryButton(key: const ValueKey('weekly-review-copy'), label: t.weeklyReviewCopy, onTap: _copy),
      const SizedBox(height: 10),
      GhostButton(label: t.shareAsFile, icon: PhosphorIconsRegular.shareNetwork, onTap: _share),
      if (reviews.isNotEmpty) ...[
        const SizedBox(height: 8),
        coachSheetLabel(context, t.weeklyReviewPast),
        for (final r in reviews)
          Pressable(
            key: ValueKey('weekly-review-past-${r.weekStart}'),
            scale: 0.98,
            onTap: () => setState(() => _past = r),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_rangeOf(r), style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text)),
                    if (r.summary.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(r.summary.split('\n').first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary)),
                    ],
                  ]),
                ),
                const SizedBox(width: 8),
                Icon(PhosphorIconsRegular.caretRight, size: 14, color: gc.textTertiary),
              ]),
            ),
          ),
      ],
    ];
  }

  List<Widget> _pastePage(BuildContext context) {
    final gc = context.gc;
    final empty = _answer.text.trim().isEmpty;
    final reply = _reply;
    return [
      TextField(
        key: const ValueKey('weekly-review-answer'),
        controller: _answer,
        minLines: reply?.ok == true ? 2 : 5,
        maxLines: reply?.ok == true ? 2 : 9,
        keyboardType: TextInputType.multiline,
        onChanged: (_) => setState(() {}),
        style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.text, height: 1.35),
        cursorColor: gc.accent,
        decoration: InputDecoration(
          hintText: t.mealAiPasteHint,
          hintStyle: AppTheme.f(14, weight: FontWeight.w500, color: gc.textTertiary),
          filled: true,
          fillColor: gc.bgRaised2,
          contentPadding: const EdgeInsets.all(16),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _chip(gc, PhosphorIconsRegular.clipboardText, t.pasteAction, _paste),
        _chip(gc, PhosphorIconsRegular.fileArrowUp, t.chooseFile, _file),
      ]),
      const SizedBox(height: 16),
      PrimaryButton(
        key: const ValueKey('weekly-review-read'),
        label: t.mealAiReview,
        bg: empty ? gc.bgRaised2 : gc.ember,
        fg: empty ? gc.textTertiary : gc.onEmber,
        onTap: _read,
      ),
      if (reply != null) ...[const SizedBox(height: 22), ..._result(context, reply)],
    ];
  }

  List<Widget> _result(BuildContext context, CoachReviewReply reply) {
    final gc = context.gc;
    if (!reply.ok) {
      return [
        Container(
          key: const ValueKey('weekly-review-error'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: gc.bgRaised2,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gc.warn.withValues(alpha: 0.55)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(reply.error == CoachReviewError.truncated ? t.weeklyReviewTruncated : t.weeklyReviewMalformed,
                style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
            const SizedBox(height: 6),
            Text(t.weeklyReviewFixHint,
                style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.45)),
            const SizedBox(height: 12),
            _chip(gc, PhosphorIconsRegular.copy, t.weeklyReviewCopyFix, _copyFix, bg: gc.bgRaised),
          ]),
        ),
      ];
    }
    final accepted = _checked.whereType<CoachAcceptedSuggestion>().toList();
    final rejected = _checked.whereType<CoachRejectedSuggestion>().toList();
    return [
      ..._texts(context, reply.summary, reply.wentWell, reply.improve, reply.nextWeek),
      if (_checked.isNotEmpty) ...[
        coachSheetLabel(context, t.weeklyReviewSuggestions),
        if (accepted.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(t.weeklyReviewSuggestionsHint,
                style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary, height: 1.35)),
          ),
        for (final a in accepted) _suggestion(context, a.title, a.reason, null),
        for (final r in rejected) _suggestion(context, r.text, r.reason, t.weeklyReviewNotApplied(r.why)),
      ],
      const SizedBox(height: 18),
      PrimaryButton(key: const ValueKey('weekly-review-save'), label: t.weeklyReviewSave, onTap: _save),
    ];
  }

  List<Widget> _pastSuggestions(BuildContext context, CoachWeeklyReview r) {
    final proposals = {for (final p in fit.coachProposals) p.id: p};
    final made = [for (final id in r.proposalIds) ?proposals[id]];
    if (made.isEmpty && r.rejected.isEmpty) return const [];
    return [
      coachSheetLabel(context, t.weeklyReviewSuggestions),
      for (final p in made)
        _suggestion(context, p.title, p.rationale, null, state: switch (p.state) {
          CoachProposalState.pending => t.weeklyReviewWaiting,
          CoachProposalState.applied => t.weeklyReviewApplied,
          _ => t.weeklyReviewSetAside,
        }),
      for (final x in r.rejected) _suggestion(context, x.text, '', t.weeklyReviewNotApplied(x.why)),
    ];
  }

  Widget _suggestion(BuildContext context, String title, String reason, String? notApplied, {String? state}) {
    final gc = context.gc;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: gc.bgRaised2,
        borderRadius: BorderRadius.circular(16),
        border: notApplied == null ? null : Border.all(color: gc.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(title,
                style: AppTheme.f(14,
                    weight: FontWeight.w700, color: notApplied == null ? gc.text : gc.textSecondary, height: 1.3)),
          ),
          if (state != null) ...[
            const SizedBox(width: 8),
            Text(state, style: AppTheme.f(11.5, weight: FontWeight.w700, color: gc.textTertiary)),
          ],
        ]),
        if (reason.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(reason, style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4)),
        ],
        if (notApplied != null) ...[
          const SizedBox(height: 6),
          Text(notApplied, style: AppTheme.f(12, weight: FontWeight.w600, color: gc.warn, height: 1.35)),
        ],
      ]),
    );
  }

  List<Widget> _texts(BuildContext context, String summary, List<String> well, List<String> improve, List<String> next) {
    final gc = context.gc;
    Widget points(List<String> list) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final p in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Container(width: 5, height: 5, decoration: BoxDecoration(color: gc.textTertiary, shape: BoxShape.circle)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(p, style: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.text, height: 1.4))),
              ]),
            ),
        ]);
    return [
      if (summary.isNotEmpty)
        Text(summary, style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text, height: 1.45)),
      if (well.isNotEmpty) ...[coachSheetLabel(context, t.weeklyReviewWentWell), points(well)],
      if (improve.isNotEmpty) ...[coachSheetLabel(context, t.weeklyReviewImprove), points(improve)],
      if (next.isNotEmpty) ...[coachSheetLabel(context, t.weeklyReviewNextWeek), points(next)],
    ];
  }

  Widget _chip(GymColors gc, IconData icon, String label, VoidCallback onTap, {Color? bg}) => Pressable(
        onTap: onTap,
        scale: 0.95,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: bg ?? gc.bgRaised2, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: gc.text),
            const SizedBox(width: 7),
            Text(label, style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.text)),
          ]),
        ),
      );
}
