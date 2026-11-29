// SPDX-License-Identifier: GPL-3.0-only
// The week a weekly review looks at, as plain values: no app model and no engine types, so the prompt builder and
// its tests need neither. Units are fixed (kg, cm, kcal, grams, millilitres, minutes); all formatting happens in the
// prompt builder.

/// Everything the weekly review prompt says about one week.
final class WeeklyReviewBrief {
  const WeeklyReviewBrief({
    required this.from,
    required this.to,
    required this.person,
    required this.days,
    required this.sessions,
    required this.sports,
    required this.totals,
    this.previousTotals,
    required this.exercises,
    required this.muscles,
    this.maxSetsStep,
    this.maxKcalStep,
  });

  /// The first and the last day of the range (ISO `yyyy-mm-dd`, both inclusive).
  final String from, to;
  final ReviewPerson person;

  /// Every day of the range, the days with nothing logged included, in date order.
  final List<ReviewFoodDay> days;
  final List<ReviewSession> sessions;

  /// The sport sessions logged in the range. The weekly sports are in [ReviewPerson.plannedSports].
  final List<ReviewSport> sports;
  final ReviewTotals totals;

  /// The same totals for the seven days before [from], or null when nothing was logged then.
  final ReviewTotals? previousTotals;

  /// The exercises the user can do at their gyms: the only ids a swap may name.
  final List<ReviewExercise> exercises;

  /// The muscle names a suggestion may use.
  final List<String> muscles;

  /// The largest change a suggestion may make at once: weekly sets for one muscle, and daily calories. Null when
  /// the prompt should not state one.
  final int? maxSetsStep, maxKcalStep;
}

/// Calories and macros in grams.
final class ReviewMacros {
  const ReviewMacros({required this.kcal, required this.protein, required this.carbs, required this.fat});
  final int kcal, protein, carbs, fat;
}

/// The coach's current training block.
final class ReviewBlock {
  const ReviewBlock({required this.kind, required this.week, required this.weeks});

  /// For example `hypertrophy` or `strength`.
  final String kind;

  /// This week's number in the block (1-based) and the block's length.
  final int week, weeks;
}

/// The person and their plan.
final class ReviewPerson {
  const ReviewPerson({
    this.sex,
    this.age,
    this.heightCm,
    this.weightKg,
    this.weighIns = const [],
    this.trend4wKg,
    this.weeklyTargetKg,
    this.goal,
    this.status,
    this.block,
    this.phase,
    this.targets,
    this.restTargets,
    this.plannedSports = const [],
    this.answers = const {},
  });

  final String? sex;
  final int? age;
  final double? heightCm;

  /// The latest bodyweight.
  final double? weightKg;

  /// Each weigh-in in the range: day and kg.
  final List<(String, double)> weighIns;

  /// The bodyweight change over the last four weeks, in kg.
  final double? trend4wKg;

  /// The bodyweight change the user aims for per week, in kg (negative to lose).
  final double? weeklyTargetKg;

  /// The coach goal and training status, as the coach names them.
  final String? goal, status;
  final ReviewBlock? block;

  /// The nutrition phase (for example `maintain`).
  final String? phase;

  /// The day's nutrition targets; [restTargets] is set when rest days have their own.
  final ReviewMacros? targets, restTargets;

  /// The sports in the user's week, one line each (for example `football, Wednesday, 90 min`).
  final List<String> plannedSports;

  /// The coaching profile's other answers: question → answer.
  final Map<String, String> answers;
}

/// One logged workout.
final class ReviewSession {
  const ReviewSession({
    required this.day,
    required this.routine,
    required this.minutes,
    this.sleep,
    this.energy,
    this.note,
    required this.exercises,
    this.prs = const [],
  });

  /// ISO day.
  final String day;
  final String routine;
  final int minutes;

  /// The check-in ratings, 1 to 5.
  final int? sleep, energy;
  final String? note;
  final List<ReviewExerciseLog> exercises;

  /// The records set in this session, one line each.
  final List<String> prs;
}

/// One exercise of a logged workout, every set in order.
final class ReviewExerciseLog {
  const ReviewExerciseLog({required this.id, required this.name, required this.sets});
  final String id, name;
  final List<ReviewSet> sets;
}

/// One set.
final class ReviewSet {
  const ReviewSet({required this.type, required this.kg, required this.reps, this.effort, this.done = true});

  /// `normal`, `warmup`, `drop`, `failure`, `restPause` or `cluster`.
  final String type;
  final double kg;
  final int reps;

  /// The logged RPE, when there is one.
  final double? effort;

  /// False for a set that was planned but not done.
  final bool done;
}

/// One day's food.
final class ReviewFoodDay {
  const ReviewFoodDay({
    required this.day,
    this.foods = const [],
    this.kcal = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.goals,
    this.trainingDay,
    this.waterMl = 0,
    this.supplements = const [],
    this.fastHours,
  });

  /// ISO day.
  final String day;
  final List<ReviewFood> foods;

  /// The day's totals.
  final int kcal, protein, carbs, fat;

  /// The day's goals, when the user has any.
  final ReviewMacros? goals;

  /// Whether the day counts as a training day for the goals, or null when the goals are the same every day.
  final bool? trainingDay;
  final int waterMl;

  /// The supplements taken that day.
  final List<String> supplements;

  /// The hours of a fast that ended that day.
  final double? fastHours;

  /// Whether nothing at all was logged that day.
  bool get empty => foods.isEmpty && waterMl == 0 && supplements.isEmpty && fastHours == null;
}

/// One food entry.
final class ReviewFood {
  const ReviewFood({
    required this.meal,
    required this.name,
    this.grams,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });
  final String meal, name;
  final double? grams;
  final int kcal;
  final double protein, carbs, fat;
}

/// One logged sport session.
final class ReviewSport {
  const ReviewSport({required this.day, required this.sport, required this.intensity, required this.minutes});
  final String day, sport, intensity;
  final int minutes;
}

/// A week's training totals.
final class ReviewTotals {
  const ReviewTotals({
    required this.sessions,
    required this.sets,
    required this.volumeKg,
    this.setsPerMuscle = const {},
    this.targetsPerMuscle = const {},
  });
  final int sessions, sets;
  final double volumeKg;

  /// Hard sets per muscle name, and the coach's weekly target per muscle name.
  final Map<String, double> setsPerMuscle, targetsPerMuscle;
}

/// An exercise the user can do.
final class ReviewExercise {
  const ReviewExercise({required this.id, required this.name, required this.muscle, required this.equipment});
  final String id, name, muscle, equipment;
}
