// SPDX-License-Identifier: GPL-3.0-only
// N-CHO-02: training-day and rest-day carbs from one daily target.
import 'package:coach_nutrition/coach_nutrition.dart';
import 'package:test/test.dart';

DayTypeTargets? _split(int kcal, double p, double f, double c, double cMin, int days) => splitByDayType(
      MacroTargets(kcal: kcal, proteinG: p, fatG: f, fatMinG: 50, carbsG: c, carbsMinG: cMin),
      trainingDaysPerWeek: days,
    );

void main() {
  test('no split without a training day or without a rest day', () {
    expect(_split(2500, 160, 70, 300, 150, 0), isNull);
    expect(_split(2500, 160, 70, 300, 150, 7), isNull);
  });

  test('4 training days: 20 % more carbs on training days, the week keeps its carbs', () {
    final s = _split(2500, 160, 70, 300, 150, 4)!;
    expect(s.training.carbsG, 360); // 300 + 60
    expect(s.rest.carbsG, 220); // 300 − 60·4/3
    expect(4 * s.training.carbsG + 3 * s.rest.carbsG, 7 * 300);
    expect(s.training.proteinG, 160);
    expect(s.rest.proteinG, 160);
    expect(s.training.fatG, 70);
    expect(s.rest.fatG, 70);
    expect(s.training.kcal, 160 * 4 + 70 * 9 + 360 * 4);
    expect(s.rest.kcal, 160 * 4 + 70 * 9 + 220 * 4);
  });

  test('1 and 6 training days split too, and the week keeps its carbs within the rounding', () {
    for (final days in [1, 6]) {
      final s = _split(2500, 160, 70, 300, 100, days)!;
      expect(s.training.carbsG, greaterThan(300));
      expect(s.rest.carbsG, lessThan(300));
      expect(days * s.training.carbsG + (7 - days) * s.rest.carbsG, closeTo(7 * 300, 7 * 2.5), reason: '$days');
    }
  });

  test('rest-day carbs never go below the minimum: the shift shrinks', () {
    final s = _split(2000, 160, 60, 200, 160, 5)!; // 20 % = 40 g → rest days at 100 g, under 160 g
    expect(s.rest.carbsG, greaterThanOrEqualTo(160));
    expect(s.training.carbsG, greaterThan(200));
    expect(5 * s.training.carbsG + 2 * s.rest.carbsG, closeTo(7 * 200, 7 * 5));
  });

  test('no shift fits above the minimum → no split', () {
    expect(_split(2000, 160, 60, 160, 160, 3), isNull);
  });

  test('grams are whole multiples of 5', () {
    final s = _split(2310, 150, 65, 287, 140, 3)!;
    expect(s.training.carbsG % 5, 0);
    expect(s.rest.carbsG % 5, 0);
  });

  test('the rule is named', () => expect(_split(2500, 160, 70, 300, 150, 4)!.ruleIds, ['N-CHO-02']));
}
