// SPDX-License-Identifier: GPL-3.0-only
// The bottom bar's fourth slot: Nutrition while the nutrition tracker is on, else Exercises as upstream has it.
import 'package:flutter/widgets.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/svg_icon.dart';
import '../../widgets/ui_kit.dart';

/// One tab of the bottom bar: its route, its two icons, its label and what tapping it does.
typedef CoachTab = ({String route, IconData icon, IconData iconFill, String label, VoidCallback go});

/// The tab in the bar's fourth slot (the third tab item): Nutrition while it is on, else upstream's Exercises.
CoachTab coachSlotTab() => fit.nutritionBeta
    ? (
        route: 'nutrition',
        icon: PhosphorIconsRegular.forkKnife,
        iconFill: PhosphorIconsFill.forkKnife,
        label: t.nutrition,
        go: fit.goNutrition,
      )
    : (
        route: 'exercises',
        icon: PhosphorIconsRegular.barbell,
        iconFill: PhosphorIconsFill.barbell,
        label: t.exercises,
        go: fit.goExercises,
      );

/// Whether Nutrition is a tab of the bar. It then has no card on Home: the bar is the way in.
bool coachNutritionIsTab() => coachSlotTab().route == 'nutrition';

/// Opens the exercise library from Progress's header on wide screens while the library has no tab of its own.
/// Draws nothing otherwise. Phones show [CoachLibraryRow] instead.
class CoachLibraryButton extends StatelessWidget {
  const CoachLibraryButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (coachSlotTab().route == 'exercises') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: RoundAction(
        size: 40,
        label: t.exercises,
        onTap: () => fit.pushRoute('exercises'),
        child: Icon(PhosphorIconsRegular.barbell, size: 17, color: context.gc.textSecondary),
      ),
    );
  }
}

/// The library's back arrow while it was opened on top of another page (sized like the library's own buttons).
class CoachLibraryBack extends StatelessWidget {
  const CoachLibraryBack({super.key});

  @override
  Widget build(BuildContext context) => RoundAction(
        size: _backSize,
        label: sentenceCase(t.back),
        onTap: fit.popRoute,
        child: SvgPathIcon(Ic.chevronLeft, size: 16, color: context.gc.text),
      );
}

const _backSize = 40.0;

/// The width [CoachLibraryBack] takes, gap included, so the library's title can make room for it.
const coachLibraryBackRoom = _backSize + 12;

/// The exercise library's row under Progress's title on a phone, where the header has no room for another button.
/// Draws nothing while the library has a tab of its own.
class CoachLibraryRow extends StatelessWidget {
  const CoachLibraryRow({super.key});

  @override
  Widget build(BuildContext context) {
    if (coachSlotTab().route == 'exercises') return const SizedBox.shrink();
    final gc = context.gc;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        label: t.exercises,
        excludeSemantics: true,
        child: Pressable(
          scale: 0.97,
          onTap: () => fit.pushRoute('exercises'),
          child: SoftCard(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 14, 12).resolve(Directionality.of(context)),
            radius: 18,
            child: Row(children: [
              Icon(PhosphorIconsRegular.barbell, size: 19, color: gc.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.exercises,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
                  const SizedBox(height: 2),
                  Text(t.libraryCount(fit.allExercises.length),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.s(11.5, weight: FontWeight.w600, color: gc.textTertiary)),
                ]),
              ),
              const SizedBox(width: 8),
              Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
            ]),
          ),
        ),
      ),
    );
  }
}
