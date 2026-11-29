// SPDX-License-Identifier: GPL-3.0-only
// The bottom bar's fourth slot: Nutrition while the nutrition tracker is on, else Exercises as upstream has it.
import 'package:flutter/widgets.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';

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
