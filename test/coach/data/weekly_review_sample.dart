// SPDX-License-Identifier: GPL-3.0-only
// A week for the weekly review tests: two workouts (one with a warm-up and a skipped set), three food days (one
// empty), one sport session, a previous week and five exercises.
import 'package:gymmane/coach/review/review_brief.dart';

/// The number of sets in [sampleBrief]'s workouts, the warm-up and the skipped set included.
const sampleSetCount = 8;

WeeklyReviewBrief sampleBrief() => const WeeklyReviewBrief(
      from: '2026-11-16',
      to: '2026-11-18',
      person: ReviewPerson(
        sex: 'male',
        age: 34,
        heightCm: 180,
        weightKg: 81.2,
        weighIns: [('2026-11-16', 81.4), ('2026-11-18', 81.2)],
        trend4wKg: 0.6,
        weeklyTargetKg: 0.25,
        goal: 'lean gain',
        status: 'intermediate',
        block: ReviewBlock(kind: 'hypertrophy', week: 2, weeks: 5),
        phase: 'lean gain',
        targets: ReviewMacros(kcal: 2900, protein: 160, carbs: 380, fat: 80),
        restTargets: ReviewMacros(kcal: 2600, protein: 160, carbs: 305, fat: 80),
        plannedSports: ['football, Wednesday, 90 min'],
        answers: {'Session length': '60 min', 'Priority': 'chest'},
      ),
      days: [
        ReviewFoodDay(
          day: '2026-11-16',
          foods: [
            ReviewFood(meal: 'breakfast', name: 'Rolled oats', grams: 80, kcal: 300, protein: 10, carbs: 54, fat: 5),
            ReviewFood(meal: 'lunch', name: 'Chicken breast, grilled', grams: 200, kcal: 330, protein: 62, carbs: 0, fat: 7),
          ],
          kcal: 630,
          protein: 72,
          carbs: 54,
          fat: 12,
          goals: ReviewMacros(kcal: 2900, protein: 160, carbs: 380, fat: 80),
          trainingDay: true,
          waterMl: 2000,
          supplements: ['Creatine'],
        ),
        ReviewFoodDay(day: '2026-11-17'),
        ReviewFoodDay(
          day: '2026-11-18',
          foods: [
            ReviewFood(meal: 'dinner', name: 'Salmon', grams: 150, kcal: 310, protein: 30, carbs: 0, fat: 21),
          ],
          kcal: 310,
          protein: 30,
          carbs: 0,
          fat: 21,
          goals: ReviewMacros(kcal: 2600, protein: 160, carbs: 305, fat: 80),
          trainingDay: false,
          fastHours: 16,
        ),
      ],
      sessions: [
        ReviewSession(
          day: '2026-11-16',
          routine: 'Upper A',
          minutes: 62,
          sleep: 4,
          energy: 3,
          note: 'Shoulder a bit tight',
          exercises: [
            ReviewExerciseLog(id: 'bench_press', name: 'Bench press', sets: [
              ReviewSet(type: 'warmup', kg: 40, reps: 10),
              ReviewSet(type: 'normal', kg: 80, reps: 8, effort: 8),
              ReviewSet(type: 'normal', kg: 80, reps: 7),
              ReviewSet(type: 'normal', kg: 80, reps: 0, done: false),
            ]),
            ReviewExerciseLog(id: 'barbell_row', name: 'Barbell row', sets: [
              ReviewSet(type: 'normal', kg: 70, reps: 10),
              ReviewSet(type: 'normal', kg: 70, reps: 9),
            ]),
          ],
          prs: ['Bench press: best estimated one-rep max'],
        ),
        ReviewSession(
          day: '2026-11-18',
          routine: 'Lower A',
          minutes: 55,
          exercises: [
            ReviewExerciseLog(id: 'back_squat', name: 'Back squat', sets: [
              ReviewSet(type: 'normal', kg: 100, reps: 6),
              ReviewSet(type: 'normal', kg: 100, reps: 6),
            ]),
          ],
        ),
      ],
      sports: [ReviewSport(day: '2026-11-17', sport: 'Football', intensity: 'hard', minutes: 90)],
      totals: ReviewTotals(
        sessions: 2,
        sets: 6,
        volumeKg: 3730,
        setsPerMuscle: {'chest': 2, 'back': 2, 'quads': 2},
        targetsPerMuscle: {'chest': 12, 'back': 12, 'quads': 10},
      ),
      previousTotals: ReviewTotals(
        sessions: 3,
        sets: 30,
        volumeKg: 15200,
        setsPerMuscle: {'chest': 10, 'back': 10, 'quads': 10},
        targetsPerMuscle: {'chest': 12, 'back': 12, 'quads': 10},
      ),
      exercises: [
        ReviewExercise(id: 'bench_press', name: 'Bench press', muscle: 'chest', equipment: 'barbell'),
        ReviewExercise(id: 'incline_db_press', name: 'Incline dumbbell press', muscle: 'chest', equipment: 'dumbbell'),
        ReviewExercise(id: 'barbell_row', name: 'Barbell row', muscle: 'back', equipment: 'barbell'),
        ReviewExercise(id: 'back_squat', name: 'Back squat', muscle: 'quads', equipment: 'barbell'),
        ReviewExercise(id: 'leg_press', name: 'Leg press', muscle: 'quads', equipment: 'machine'),
      ],
      muscles: ['chest', 'back', 'side_delts', 'quads', 'hamstrings'],
      maxSetsStep: 2,
      maxKcalStep: 200,
    );
