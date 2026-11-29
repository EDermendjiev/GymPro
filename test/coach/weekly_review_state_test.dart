// SPDX-License-Identifier: GPL-3.0-only
// The weekly review: its module switch.
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/adapters/review_brief_adapter.dart';
import 'package:gymmane/coach/coach.dart';
import 'package:gymmane/coach/review/review_prompt.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/nutrition.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _mon = DateTime(2026, 11, 16), _sun = DateTime(2026, 11, 22);

/// A plan, two workouts and two food entries in the week of Monday 16 November, a sport session on the Wednesday.
void _week() {
  fit.bodyweight.add(BodyweightEntry(DateTime(2026, 11, 16, 8), 80));
  fit.coachApplyAnswers(
      CoachAnswers(goal: CoachGoal.leanGain, status: CoachStatus.intermediate, days: const [1, 2, 4, 5]));
  final ex = fit.allExercises.first;
  fit.sessions.add(LoggedSession(DateTime(2026, 11, 16, 18), 3600, [
    LoggedExercise(ex.id, ex.name, ex.primary, [LoggedSet(10, 40, kind: SetKind.warmup), LoggedSet(8, 60), LoggedSet(7, 60)]),
  ], sleep: 4));
  fit.sessions.add(LoggedSession(DateTime(2026, 11, 19, 18), 2700, [
    LoggedExercise(ex.id, ex.name, ex.primary, [LoggedSet(8, 62.5)]),
  ]));
  fit.sessions.add(LoggedSession(DateTime(2026, 11, 12, 18), 2700, [
    LoggedExercise(ex.id, ex.name, ex.primary, [LoggedSet(8, 55)]),
  ])); // the week before
  fit.foodLog.add(FoodEntry(
      id: 'f1', at: DateTime(2026, 11, 16, 8), meal: Meal.breakfast, name: 'Oats', per: const Macros(kcal: 300, protein: 10)));
  fit.foodLog.add(FoodEntry(
      id: 'f2', at: DateTime(2026, 11, 17, 13), meal: Meal.lunch, name: 'Rice', per: const Macros(kcal: 400, carbs: 80)));
  fit.logCoachSport(DateTime(2026, 11, 18), fit.coachSportChoices.first.id, CoachSportIntensity.hard, 60);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    fit.coachClock = () => DateTime(2026, 11, 22, 9); // a Sunday
    setAppLanguage('en');
  });
  tearDown(() => fit.coachClock = DateTime.now);

  group('brief', () {
    test('the week as logged: sessions, sets, foods, every day, sport, last week', () {
      fit.setNutritionBeta(true);
      _week();
      final b = coachReviewBrief(fit, from: _mon, to: _sun);
      expect(b.from, '2026-11-16');
      expect(b.to, '2026-11-22');
      expect(b.sessions, hasLength(2));
      expect([for (final s in b.sessions) s.day], ['2026-11-16', '2026-11-19']);
      expect(b.sessions.first.minutes, 60);
      expect(b.sessions.first.sleep, 4);
      final sets = b.sessions.first.exercises.single.sets;
      expect(sets, hasLength(3));
      expect(sets.first.type, 'warmup');
      expect(sets[1].kg, 60);
      expect(sets[1].reps, 8);
      expect(b.days, hasLength(7));
      expect([for (final d in b.days) ...d.foods.map((f) => f.name)], ['Oats', 'Rice']);
      expect(b.days.first.kcal, 300);
      expect(b.days[2].empty, isTrue);
      expect(b.sports, hasLength(1));
      expect(b.sports.single.day, '2026-11-18');
      expect(b.sports.single.intensity, 'hard');
      expect(b.totals.sessions, 2);
      expect(b.totals.sets, 3); // working sets: the warm-up does not count
      expect(b.totals.setsPerMuscle, isNotEmpty);
      expect(b.totals.targetsPerMuscle, isNotEmpty); // the plan's block
      expect(b.previousTotals?.sessions, 1);
      expect(b.person.weighIns, [('2026-11-16', 80.0)]);
      expect(b.person.goal, 'lean_gain');
      expect(b.person.block?.week, 1);
      expect(b.person.answers['Training days'], 'Monday, Tuesday, Thursday, Friday');
      expect(b.exercises, isNotEmpty);
      expect(b.exercises.map((e) => e.muscle), everyElement(isNot(contains(' '))));
      expect(b.muscles, contains('chest'));
      // The prompt from it carries the data.
      final prompt = buildWeeklyReviewPrompt(b);
      expect(prompt, contains('- 2026-11-18: nothing logged'));
      expect(prompt, contains('Oats'));
      expect(prompt, contains('sleep 4/5'));
    });

    test('a week with nothing logged still lists every day', () {
      final b = coachReviewBrief(fit, from: _mon, to: _sun);
      expect(b.sessions, isEmpty);
      expect(b.days, hasLength(7));
      expect(b.days.every((d) => d.empty), isTrue);
      expect(b.previousTotals, isNull);
      expect(b.totals.targetsPerMuscle, isEmpty);
    });
  });

  group('module', () {
    test('review defaults on when another module is on', () {
      final c = CoachData.fromJson({'v': 1, 'on': {'progression': true}});
      expect(c.isOn(CoachModule.review), isTrue);
    });

    test('review stays off when everything else is off', () {
      expect(CoachData.fromJson({'v': 1}).isOn(CoachModule.review), isFalse);
      expect(CoachData.empty().isOn(CoachModule.review), isFalse);
      expect(CoachData.empty().isEmpty, isTrue);
    });

    test('an explicit off is kept', () {
      final c = CoachData.fromJson({'v': 1, 'on': {'progression': true, 'review': false}});
      expect(c.isOn(CoachModule.review), isFalse);
      expect(CoachData.fromJson(c.toJson()).isOn(CoachModule.review), isFalse);
    });

    test('an explicit on is kept with every other module off', () {
      final c = CoachData.empty().withModule(CoachModule.review, true);
      expect(c.isOn(CoachModule.review), isTrue);
      expect(c.isEmpty, isFalse);
      expect(CoachData.fromJson(c.toJson()).isOn(CoachModule.review), isTrue);
    });

    test('nothing stored: it follows the other modules, also after a save and load', () {
      var c = CoachData.empty().withModule(CoachModule.progression, true);
      expect(c.isOn(CoachModule.review), isTrue);
      c = CoachData.fromJson(c.toJson());
      expect(c.toJson()['on'], isNot(contains('review')));
      c = c.withModule(CoachModule.progression, false);
      expect(c.isOn(CoachModule.review), isFalse);
    });

    test('switching another module leaves an explicit choice alone', () {
      var c = CoachData.empty().withModule(CoachModule.review, false).withModule(CoachModule.progression, true);
      expect(c.isOn(CoachModule.review), isFalse);
      c = c.withModule(CoachModule.review, true).withModule(CoachModule.progression, false);
      expect(c.isOn(CoachModule.review), isTrue);
    });
  });

  group('week', () {
    test('Monday weeks: on Sunday the week ending today, midweek the week before', () {
      fit.coachClock = () => DateTime(2026, 11, 22, 9);
      expect(fit.coachReviewWeek(), (from: DateTime(2026, 11, 16), to: DateTime(2026, 11, 22)));
      fit.coachClock = () => DateTime(2026, 11, 18, 9);
      expect(fit.coachReviewWeek(), (from: DateTime(2026, 11, 9), to: DateTime(2026, 11, 15)));
      fit.coachClock = () => DateTime(2026, 11, 16, 9);
      expect(fit.coachReviewWeek(), (from: DateTime(2026, 11, 9), to: DateTime(2026, 11, 15)));
    });

    test('Sunday weeks and the last 7 days', () {
      fit.setWeekStart(DateTime.sunday);
      fit.coachClock = () => DateTime(2026, 11, 21, 9); // a Saturday, the week's last day
      expect(fit.coachReviewWeek(), (from: DateTime(2026, 11, 15), to: DateTime(2026, 11, 21)));
      fit.coachClock = () => DateTime(2026, 11, 22, 9);
      expect(fit.coachReviewWeek(), (from: DateTime(2026, 11, 15), to: DateTime(2026, 11, 21)));
      expect(fit.coachReviewWeek(last7: true), (from: DateTime(2026, 11, 16), to: DateTime(2026, 11, 22)));
    });
  });

  group('save', () {
    /// A swap of the first exercise of the plan for one the plan does not hold.
    Map<String, dynamic> swap() {
      final plan = CoachFacade.blockExerciseIds(fit.coach, fit.coachClock());
      final from = plan.first;
      final to = fit.allExercises.firstWhere((e) => !plan.contains(e.id) && fit.fitsHere(e)).id;
      return {'kind': 'exercise_swap', 'from': from, 'to': to, 'reason': 'Shoulder'};
    }

    CoachReviewReply reply(List<Map<String, dynamic>> suggestions) =>
        CoachReviewReply(summary: 'Good week.', wentWell: const ['Two sessions'], suggestions: suggestions);

    test('an accepted swap waits for the user, and applying it changes the plan', () {
      _week();
      final s = swap();
      expect(coachTierFor(CoachProposalKind.exerciseSwap), CoachAutonomyTier.applyWithUndo); // normally by itself
      fit.coachSaveReview(reply([
        s,
        {'kind': 'volume_change', 'muscle': 'neck', 'setsDelta': 1, 'reason': 'x'},
      ]));
      final review = fit.coachReviews.single;
      expect(review.weekStart, '2026-11-16');
      expect(review.weekEnd, '2026-11-22');
      expect(review.summary, 'Good week.');
      expect(review.wentWell, ['Two sessions']);
      expect(review.proposalIds, hasLength(1));
      expect(review.rejected.single.why, contains('not a muscle the coach tracks'));
      final p = fit.coachProposals.firstWhere((p) => p.id == review.proposalIds.single);
      expect(p.state, CoachProposalState.pending);
      expect(p.record['source'], coachWeeklyReviewSource);
      expect(p.kind, CoachProposalKind.exerciseSwap);
      expect(fit.coachCardProposals.map((x) => x.id), contains(p.id)); // on Home like the coach's own
      expect(CoachFacade.blockExerciseIds(fit.coach, fit.coachClock()), contains(s['from']));
      expect(fit.applyCoachProposal(p.id), isTrue);
      final plan = CoachFacade.blockExerciseIds(fit.coach, fit.coachClock());
      expect(plan, contains(s['to']));
      expect(plan, isNot(contains(s['from'])));
    });

    test('saving again for the same week replaces the review', () {
      _week();
      fit.coachSaveReview(reply(const []));
      expect(fit.coachHasReview(), isTrue);
      fit.coachSaveReview(const CoachReviewReply(summary: 'Second look.'));
      expect(fit.coachReviews.single.summary, 'Second look.');
      fit.coachSaveReview(const CoachReviewReply(summary: 'Seven days.'), last7: true);
      expect(fit.coachReviews, hasLength(1)); // on a Sunday the last 7 days are the week
    });

    test('only the last weeks are kept, newest first', () {
      _week();
      for (var i = 0; i < coachReviewsKept + 2; i++) {
        fit.coachClock = () => DateTime(2026, 11, 22 + 7 * i, 9);
        fit.coachSaveReview(CoachReviewReply(summary: 'w$i'));
      }
      expect(fit.coachReviews, hasLength(coachReviewsKept));
      expect(fit.coachReviews.first.summary, 'w${coachReviewsKept + 1}');
    });

    test('the card is due on the last day of the week, gone after a save or Not now, and off with the module', () {
      _week();
      expect(fit.coachReviewDue, isTrue);
      fit.coachDismissReviewCard();
      expect(fit.coachReviewDue, isFalse);
      fit.coachClock = () => DateTime(2026, 11, 29, 9);
      expect(fit.coachReviewDue, isTrue); // a new week
      fit.coachSaveReview(reply(const []));
      expect(fit.coachReviewDue, isFalse);
      fit.coachClock = () => DateTime(2026, 12, 2, 9);
      expect(fit.coachReviewDue, isFalse); // midweek
      fit.coachClock = () => DateTime(2026, 12, 6, 9);
      expect(fit.coachReviewDue, isTrue);
      fit.setCoachModule(CoachModule.review, false);
      expect(fit.coachReviewDue, isFalse);
      expect(fit.coachReviews, isEmpty);
    });

    test('backup round trip keeps the reviews; reset clears them', () {
      _week();
      fit.coachSaveReview(reply([swap()]));
      final again = CoachData.fromJson(fit.coach.toJson());
      expect(again.weeklyReviews, fit.coach.weeklyReviews);
      expect(again.weeklyReviews.single['proposalIds'], hasLength(1));
      fit.resetAllData();
      expect(fit.coach.weeklyReviews, isEmpty);
    });

    test('the prompt is built for the review week', () {
      _week();
      expect(fit.coachReviewPrompt(), contains('2026-11-16 to 2026-11-22'));
      fit.coachClock = () => DateTime(2026, 11, 25, 9);
      expect(fit.coachReviewPrompt(), contains('2026-11-16 to 2026-11-22'));
      expect(fit.coachReviewPrompt(last7: true), contains('2026-11-19 to 2026-11-25'));
    });

    test('the context: nutrition off rejects calories, a pending deload blocks another', () {
      _week();
      final checked = fit.coachCheckReview(reply(const [
        {'kind': 'calorie_adjust', 'toKcal': 2500, 'reason': 'x'},
        {'kind': 'deload', 'muscles': null, 'reason': 'y'},
      ]));
      expect((checked[0] as CoachRejectedSuggestion).why, 'nutrition coaching is off');
      expect(checked[1], isA<CoachAcceptedSuggestion>());
      fit.coachSaveReview(reply(const [
        {'kind': 'deload', 'muscles': null, 'reason': 'y'},
      ]));
      final again = fit.coachCheckReview(reply(const [
        {'kind': 'deload', 'muscles': ['chest'], 'reason': 'z'},
      ]));
      expect((again.single as CoachRejectedSuggestion).why, contains('already running or planned'));
    });

    test('with the nutrition module on, the calories and the floor come from the coach', () {
      _week();
      fit.setCoachModule(CoachModule.nutrition, true);
      final kcal = fit.coachNutritionTargets!.kcal;
      final ok = fit.coachCheckReview(reply([
        {'kind': 'calorie_adjust', 'toKcal': kcal + 150, 'reason': 'x'},
      ])).single;
      expect(ok, isA<CoachAcceptedSuggestion>());
      expect(((ok as CoachAcceptedSuggestion).proposal['payload'] as Map)['fromKcal'], kcal);
      final floor = CoachFacade.kcalFloor(
          bodyweightKg: fit.nutritionWeightKg, sex: fit.profile.sex, activity: fit.profile.activity, coach: fit.coach);
      expect(floor, greaterThan(1000));
      expect(floor, lessThan(kcal));
    });
  });
}
