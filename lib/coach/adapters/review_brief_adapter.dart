// SPDX-License-Identifier: GPL-3.0-only
// The app's week as a weekly review brief: what was logged between two days, the person, their plan and targets.
// Only gathering happens here; every unit and rounding choice for the text is the prompt builder's.
import '../../models/nutrition.dart';
import '../../models/workout.dart';
import '../../state/fit_state.dart';
import '../facade.dart';
import '../model/coach_data.dart';
import '../review/review_brief.dart';
import '../review/review_prompt.dart';
import 'block_input_adapter.dart' show coachIsoDay;

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// The weekly review prompt for the days [from] to [to] (both included).
String coachReviewPromptText(FitState fit, {required DateTime from, required DateTime to}) =>
    buildWeeklyReviewPrompt(coachReviewBrief(fit, from: from, to: to));

/// The brief for the days [from] to [to] (both included) from [fit].
WeeklyReviewBrief coachReviewBrief(FitState fit, {required DateTime from, required DateTime to}) {
  final a = DateTime(from.year, from.month, from.day), b = DateTime(to.year, to.month, to.day);
  final end = DateTime(b.year, b.month, b.day + 1);
  bool inside(DateTime d) => !d.isBefore(a) && d.isBefore(end);
  final days = [for (var d = a; !d.isAfter(b); d = DateTime(d.year, d.month, d.day + 1)) d];
  final span = days.length;
  final report = fit.rangeReport(a, b);
  final sessions = [for (final s in fit.sessions) if (inside(s.day)) s]..sort((x, y) => x.date.compareTo(y.date));

  final previousFrom = DateTime(a.year, a.month, a.day - span);
  final previous = fit.rangeReport(previousFrom, DateTime(a.year, a.month, a.day - 1));
  final targets = fit.coachReviewSetTargets(a);

  final sportNames = {for (final s in fit.coachSportChoices) s.id: s.name};
  return WeeklyReviewBrief(
    from: _iso(a),
    to: _iso(b),
    person: _person(fit, a, b),
    days: [for (final d in days) _foodDay(fit, d)],
    sessions: [
      for (final s in sessions)
        ReviewSession(
          day: _iso(s.day),
          routine: fit.sessionTitle(s) ?? s.name ?? '',
          minutes: (s.durationSec / 60).round(),
          sleep: s.sleep,
          energy: s.energy,
          exercises: [
            for (final e in s.exercises)
              ReviewExerciseLog(id: e.id, name: e.name, sets: [for (final x in e.sets) _set(x)]),
          ],
          prs: [
            for (final r in report.records)
              if (r.date == s.date) '${r.name}: heaviest set so far (${_n(r.kg)} kg)',
          ],
        ),
    ],
    sports: [
      for (final d in days)
        for (final l in fit.coachSportLogsOn(d))
          ReviewSport(
            day: l.day,
            sport: sportNames[l.sportId] ?? l.sportId,
            intensity: l.intensity.name,
            minutes: l.minutes,
          ),
    ],
    totals: ReviewTotals(
      sessions: report.sessions,
      sets: report.sets,
      volumeKg: report.volume,
      setsPerMuscle: fit.coachReviewMuscleSets(a),
      targetsPerMuscle: targets,
    ),
    previousTotals: previous.sessions == 0
        ? null
        : ReviewTotals(
            sessions: previous.sessions,
            sets: previous.sets,
            volumeKg: previous.volume,
            setsPerMuscle: fit.coachReviewMuscleSets(previousFrom),
            targetsPerMuscle: fit.coachReviewSetTargets(previousFrom),
          ),
    exercises: [
      for (final e in fit.allExercises)
        if (fit.fitsHere(e) && !fit.isArchived(e.id))
          ReviewExercise(
            id: e.id,
            name: e.name,
            muscle: CoachFacade.muscleName(e.primary, e.name),
            equipment: e.equipment,
          ),
    ],
    muscles: CoachFacade.trackedMuscles,
    maxSetsStep: CoachFacade.reviewLimits.setsStep,
    maxKcalStep: CoachFacade.reviewLimits.kcalStep,
  );
}

ReviewSet _set(LoggedSet s) => ReviewSet(
      type: s.kind.name,
      kg: s.weight,
      reps: s.sided ? (s.left ?? 0) + (s.right ?? 0) : s.reps,
      effort: s.rpe,
      done: (s.sided ? (s.left ?? 0) + (s.right ?? 0) : s.reps) > 0 || (s.sec ?? 0) > 0 || (s.km ?? 0) > 0,
    );

ReviewPerson _person(FitState fit, DateTime a, DateTime b) {
  final end = DateTime(b.year, b.month, b.day + 1);
  final weights = [...fit.bodyweight]..sort((x, y) => x.date.compareTo(y.date));
  final inRange = [for (final w in weights) if (!w.date.isBefore(a) && w.date.isBefore(end)) w];
  final monthAgo = DateTime(b.year, b.month, b.day - 28);
  final recent = [for (final w in weights) if (!w.date.isBefore(monthAgo) && w.date.isBefore(end)) w];
  final latest = [for (final w in weights) if (w.date.isBefore(end)) w];
  final coach = fit.coach;
  final profile = coach.profile;
  final block = fit.coachPlanSummary;
  final nutritionOn = coach.isOn(CoachModule.nutrition);
  final split = fit.coachSetsGoals ? fit.coachDayTypeTargets : null;
  final rest = fit.restGoals;
  return ReviewPerson(
    sex: fit.profile.sex,
    age: fit.profile.age,
    heightCm: fit.profile.heightCm,
    weightKg: latest.isEmpty ? fit.profile.weightKg : latest.last.kg,
    weighIns: [for (final w in inRange) (_iso(w.date), w.kg)],
    trend4wKg: recent.length < 2 ? null : recent.last.kg - recent.first.kg,
    sessionsPerWeek: fit.weeklyTarget,
    goal: profile?.goal.wire,
    status: profile?.status.wire,
    block: block == null ? null : ReviewBlock(kind: block.kind.wire, week: block.week, weeks: block.weeks),
    phase: nutritionOn ? fit.coachNutritionTargets?.phase.wire : null,
    targets: split != null
        ? ReviewMacros(
            kcal: split.training.kcal,
            protein: split.training.proteinG,
            carbs: split.training.carbsG,
            fat: split.training.fatG)
        : fit.nutritionBeta
            ? _macros(fit.activeGoals)
            : null,
    restTargets: split != null
        ? ReviewMacros(kcal: split.rest.kcal, protein: split.rest.proteinG, carbs: split.rest.carbsG, fat: split.rest.fatG)
        : rest != null && fit.nutritionBeta
            ? _macros(rest)
            : null,
    plannedSports: [
      for (final s in fit.coachSports)
        '${fit.coachSportChoices.where((c) => c.id == s.sportId).firstOrNull?.name ?? s.sportId}, '
            '${s.weekdays.map((d) => _weekdays[(d - 1) % 7]).join(' and ')}, ${s.minutes} min, ${s.intensity.name}',
    ],
    answers: {
      if (profile != null) ...{
        'Training days': profile.days.map((d) => _weekdays[(d - 1) % 7]).join(', '),
        'Session length': '${profile.minutes} min',
        'Priority': profile.priority.wire,
        'Lifestyle': profile.lifestyle.wire,
      },
    },
  );
}

ReviewFoodDay _foodDay(FitState fit, DateTime d) {
  final entries = fit.entriesOn(d);
  final total = fit.totalOn(d);
  final hasRest = fit.restGoals != null || fit.coachRestGoals() != null;
  final names = {for (final s in fit.supplements) s.id: s.name};
  final next = DateTime(d.year, d.month, d.day + 1);
  final fasts = [for (final f in fit.fasts) if (!f.end.isBefore(d) && f.end.isBefore(next)) f];
  return ReviewFoodDay(
    day: _iso(d),
    foods: [
      for (final e in entries)
        ReviewFood(
          meal: fit.mealLabel(e.meal),
          name: e.name,
          grams: e.shownGrams > 0 ? e.shownGrams : null,
          kcal: e.total.kcal.round(),
          protein: e.total.protein,
          carbs: e.total.carbs,
          fat: e.total.fat,
        ),
    ],
    kcal: total.kcal.round(),
    protein: total.protein.round(),
    carbs: total.carbs.round(),
    fat: total.fat.round(),
    goals: fit.nutritionBeta ? _macros(fit.goalsFor(d)) : null,
    trainingDay: hasRest && fit.nutritionBeta ? fit.isTrainingDay(d) : null,
    waterMl: fit.waterOn(d),
    supplements: [for (final id in fit.takenOn(d)) names[id] ?? id],
    fastHours: fasts.isEmpty ? null : fasts.fold<double>(0, (h, f) => h + f.end.difference(f.start).inMinutes / 60),
  );
}

ReviewMacros _macros(NutritionGoals g) =>
    ReviewMacros(kcal: g.kcal.round(), protein: g.protein.round(), carbs: g.carbs.round(), fat: g.fat.round());

String _iso(DateTime d) => coachIsoDay(d);

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
