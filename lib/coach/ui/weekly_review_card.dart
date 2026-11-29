// SPDX-License-Identifier: GPL-3.0-only
// The weekly review's ways in (R-WR-02): a card on Progress, and on the last day of the week a card in the coach's
// Home slot. Both draw nothing while the review module is off.
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';
import 'weekly_review_sheet.dart';

/// Progress's "Weekly review" card: the latest review's week and the first line of its summary, or an invitation.
/// With [spaced], it adds the gap the phone list puts under each card.
class CoachWeeklyReviewCard extends StatelessWidget {
  const CoachWeeklyReviewCard({super.key, this.spaced = false});

  final bool spaced;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: fit, builder: (context, _) => _card(context));

  Widget _card(BuildContext context) {
    if (!fit.coachReviewOn) return const SizedBox.shrink();
    final gc = context.gc;
    final latest = fit.coachReviews.firstOrNull;
    final line = latest == null
        ? t.weeklyReviewPrompt
        : [
            coachReviewRangeLabel(DateTime.parse(latest.weekStart), DateTime.parse(latest.weekEnd)),
            if (latest.summary.isNotEmpty) latest.summary.split('\n').first,
          ].join(' · ');
    final card = Semantics(
      button: true,
      label: t.weeklyReviewTitle,
      child: Pressable(
        key: const ValueKey('coach-weekly-review-card'),
        scale: 0.97,
        onTap: () => coachShowWeeklyReviewSheet(context),
        child: SoftCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: gc.bgRaised2, shape: BoxShape.circle),
              child: Icon(PhosphorIconsRegular.notepad, size: 18, color: gc.brass),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.weeklyReviewTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
                const SizedBox(height: 3),
                Text(line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35)),
              ]),
            ),
            const SizedBox(width: 8),
            Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
          ]),
        ),
      ),
    );
    return spaced ? Padding(padding: const EdgeInsets.only(bottom: 12), child: card) : card;
  }
}

/// The Home card on the last day of the week: "Your week is ready to review", with Review and Not now.
class CoachReviewDueCard extends StatelessWidget {
  const CoachReviewDueCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (!fit.coachReviewDue) return const SizedBox.shrink();
    final gc = context.gc;
    Widget button(String key, String label, VoidCallback onTap, {bool primary = false}) => Pill(
          key: ValueKey('coach-review-due-$key'),
          label: label,
          bg: primary ? gc.ember : gc.bgRaised2,
          fg: primary ? gc.onEmber : gc.textSecondary,
          onTap: onTap,
          hPad: 14,
          vPad: 7,
          fontSize: 12.5,
        );
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(PhosphorIconsRegular.notepad, size: 14, color: gc.brass),
          const SizedBox(width: 7),
          Flexible(
            child: Text(t.weeklyReviewTitle.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.2)),
          ),
        ]),
        const SizedBox(height: 8),
        Text(t.weeklyReviewDue, style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text, height: 1.3)),
        const SizedBox(height: 6),
        Text(t.weeklyReviewDueHint,
            style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          button('open', t.weeklyReviewOpen, () => coachShowWeeklyReviewSheet(context), primary: true),
          button('later', t.coachProposalNotNow, fit.coachDismissReviewCard),
        ]),
      ]),
    );
  }
}
