// SPDX-License-Identifier: GPL-3.0-only
// The bottom bar's fourth slot: Nutrition while the nutrition tracker is on, else Exercises as upstream has it.
import 'package:flutter/widgets.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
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
        go: fit.coachGoNutritionTab,
      )
    : (
        route: 'exercises',
        icon: PhosphorIconsRegular.barbell,
        iconFill: PhosphorIconsFill.barbell,
        label: t.exercises,
        go: fit.goExercises,
      );

/// Opens the exercise library from Progress while the library has no tab of its own. Draws nothing otherwise.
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
