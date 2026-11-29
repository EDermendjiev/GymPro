// SPDX-License-Identifier: GPL-3.0-only
// Training-day and rest-day targets from one daily target (N-CHO-02): carbohydrate moves from rest days onto
// training days, protein and fat stay put, and the week's carbohydrate (so its calories) stays what the daily
// target gives, give or take the rounding to 5 g.
import 'dart:math' as math;

import 'package:coach_kernel/coach_kernel.dart';

import 'nutrition.dart';

/// The macros of one kind of day.
class DayTypeMacros {
  const DayTypeMacros({required this.kcal, required this.proteinG, required this.fatG, required this.carbsG});

  final int kcal;
  final double proteinG;
  final double fatG;
  final double carbsG;

  Map<String, dynamic> toJson() => {'kcal': kcal, 'proteinG': proteinG, 'fatG': fatG, 'carbsG': carbsG};
}

/// A training day's and a rest day's macros, with the rules behind them.
class DayTypeTargets {
  const DayTypeTargets({required this.training, required this.rest, required this.ruleIds});

  final DayTypeMacros training;
  final DayTypeMacros rest;
  final List<String> ruleIds;

  Map<String, dynamic> toJson() => {'training': training.toJson(), 'rest': rest.toJson(), 'ruleIds': ruleIds};
}

/// Splits the daily target [t] for a week with [trainingDaysPerWeek] training days. Each training day gets a share
/// of the daily carbs on top (rounded to 5 g); the rest days give up the same amount between them. Rest days never
/// drop below the carb minimum: the shift shrinks by 5 g steps until they fit. Null when there is nothing to split
/// (no training day, no rest day, or no shift that fits).
DayTypeTargets? splitByDayType(MacroTargets t, {required int trainingDaysPerWeek}) {
  final n = trainingDaysPerWeek;
  if (n <= 0 || n >= 7) return null;
  double restFor(int shift) => t.carbsG - shift * n / (7 - n);
  var shift = round5(t.carbsG * NUTRITION.dayTypeCarbShare);
  while (shift > 0 && round5(restFor(shift)) < t.carbsMinG) {
    shift -= 5;
  }
  if (shift <= 0) return null;
  DayTypeMacros day(double carbs) => DayTypeMacros(
        kcal: (t.proteinG * 4 + t.fatG * 9 + carbs * 4).round(),
        proteinG: t.proteinG,
        fatG: t.fatG,
        carbsG: carbs,
      );
  return DayTypeTargets(
    training: day(round5(t.carbsG + shift).toDouble()),
    rest: day(math.max(t.carbsMinG, round5(restFor(shift)).toDouble())),
    ruleIds: const ['N-CHO-02'],
  );
}
