// SPDX-License-Identifier: GPL-3.0-only
// Training-day and rest-day goals while the coach sets the nutrition goals (N-CHO-02).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/coach.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/nutrition.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/screens/nutrition_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Past days, so "today only: a planned session" never plays a part.
final DateTime _trained = DateTime(2026, 11, 10);
final DateTime _rested = DateTime(2026, 11, 11);

/// A coach plan on four weekdays (Monday, Tuesday, Thursday, Friday), the nutrition module on, a logged workout on
/// [_trained] and nothing on [_rested].
void _arrange() {
  fit.bodyweight.add(BodyweightEntry(DateTime(2026, 11, 1, 8), 80));
  fit.coachApplyAnswers(
      CoachAnswers(goal: CoachGoal.leanGain, status: CoachStatus.intermediate, days: const [1, 2, 4, 5]));
  fit.setCoachModule(CoachModule.nutrition, true);
  final ex = fit.allExercises.first;
  fit.sessions.add(LoggedSession(DateTime(2026, 11, 10, 18), 3600, [
    LoggedExercise(ex.id, ex.name, ex.primary, [LoggedSet(8, 40)]),
  ]));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    fit.coachClock = () => DateTime(2026, 11, 16, 9); // a Monday
    setAppLanguage('en');
  });
  tearDown(() => fit.coachClock = DateTime.now);

  test('training days get more carbs, rest days fewer; protein and fat stay; the week keeps its calories', () {
    _arrange();
    expect(fit.isTrainingDay(_trained), isTrue);
    expect(fit.isTrainingDay(_rested), isFalse);
    final train = fit.goalsFor(_trained), rest = fit.goalsFor(_rested);
    expect(train.carbs, greaterThan(rest.carbs));
    expect(train.protein, rest.protein);
    expect(train.fat, rest.fat);
    final daily = fit.coachNutritionTargets!;
    expect(train.protein, daily.proteinG);
    expect(train.carbs, greaterThan(daily.carbsG));
    expect(rest.carbs, lessThan(daily.carbsG));
    // Four training days and three rest days: the week's calories within the rounding to 5 g of carbs.
    expect(4 * train.kcal + 3 * rest.kcal, closeTo(7 * daily.kcal, 7 * 15));
    // The other goals are the same both days.
    expect(rest.waterMl, train.waterMl);
    expect(rest.fiber, train.fiber);
    expect(fit.coachNutritionRules().length, greaterThan(CoachFacade.ruleSummaries(daily.ruleIds).length));
  });

  test('a logged sport session makes the day a training day', () {
    _arrange();
    final restCarbs = fit.goalsFor(_rested).carbs;
    fit.logCoachSport(_rested, fit.coachSportChoices.first.id, CoachSportIntensity.moderate, 60);
    expect(fit.isTrainingDay(_rested), isTrue);
    expect(fit.goalsFor(_rested).carbs, greaterThan(restCarbs));
  });

  test("the user's own goals win, as upstream; \"Use coach goals\" brings the split back", () {
    _arrange();
    fit.setNutritionGoals(const NutritionGoals(kcal: 2000, protein: 150, carbs: 200, fat: 70));
    expect(fit.coachRestGoals(), isNull);
    expect(fit.goalsFor(_rested).carbs, 200);
    expect(fit.goalsFor(_trained).carbs, 200);
    fit.useCoachGoals();
    expect(fit.coachRestGoals(), isNotNull);
    expect(fit.goalsFor(_trained).carbs, greaterThan(fit.goalsFor(_rested).carbs));
  });

  test("the user's own rest-day goals win over the coach's", () {
    _arrange();
    fit.splitRestGoals(true);
    expect(fit.goalsFor(_rested).kcal, fit.restGoals!.kcal);
  });

  test('module off → no split, as upstream', () {
    _arrange();
    fit.setCoachModule(CoachModule.nutrition, false);
    expect(fit.coachDayTypeTargets, isNull);
    expect(fit.coachRestGoals(), isNull);
    expect(fit.goalsFor(_trained).carbs, fit.goalsFor(_rested).carbs);
  });

  test('no weekday with training planned → no split', () {
    fit.bodyweight.add(BodyweightEntry(DateTime(2026, 11, 1, 8), 80));
    fit.setCoachModule(CoachModule.nutrition, true);
    expect(fit.coachNutritionTargets, isNotNull);
    expect(fit.coachDayTypeTargets, isNull);
    expect(fit.goalsFor(_trained).carbs, fit.goalsFor(_rested).carbs);
  });

  testWidgets('the coach goals card shows both days', (tester) async {
    _arrange();
    // As wide as the other goals-card test: in the test font the card's phase picker needs the room.
    tester.view.physicalSize = const Size(2400, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(onPressed: () => showGoalsSheet(context), child: const Text('open')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final d = fit.coachDayTypeTargets!;
    String energy(int kcal) => '${fit.energyOf(kcal)} ${fit.energyUnit}';
    expect(find.text(t.coachDayTypeLine(energy(d.training.kcal), energy(d.rest.kcal))), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
