// SPDX-License-Identifier: GPL-3.0-only
// The weekly review prompt: everything of the week is in it, and its reply example is valid JSON.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/review/review_brief.dart';
import 'package:gymmane/coach/review/review_prompt.dart';

import 'data/weekly_review_sample.dart';

void main() {
  final brief = sampleBrief();
  final prompt = buildWeeklyReviewPrompt(brief);

  test('the range, every session and one line per set', () {
    expect(prompt, contains('${brief.from} to ${brief.to}'));
    for (final s in brief.sessions) {
      expect(prompt, contains('${s.day}: ${s.routine}, ${s.minutes} min'));
    }
    expect('kg ×'.allMatches(prompt).length, sampleSetCount);
    expect(prompt, contains('warm-up 40 kg × 10'));
    expect(prompt, contains('80 kg × 8, RPE 8'));
    expect(prompt, contains('80 kg × — skipped'));
    expect(prompt, contains('sleep 4/5, energy 3/5'));
    expect(prompt, contains('Note: Shoulder a bit tight'));
    expect(prompt, contains('Records: Bench press: best estimated one-rep max'));
  });

  test('every food with its calories, and the empty day says so', () {
    for (final d in brief.days) {
      for (final f in d.foods) {
        expect(prompt, contains('${f.meal}: ${f.name}'));
        expect(prompt, contains(': ${f.kcal} kcal'));
      }
    }
    expect(prompt, contains('- 2026-11-17: nothing logged'));
    expect(prompt, contains('2026-11-16 (training day): 630 kcal'));
    expect(prompt, contains('2026-11-18 (rest day)'));
    expect(prompt, contains('Supplements: Creatine'));
    expect(prompt, contains('Fast: 16 h'));
  });

  test('the person, the plan, sport, both weeks and the lists', () {
    expect(prompt, contains('Weigh-ins this week: 2026-11-16 81.4 kg, 2026-11-18 81.2 kg'));
    expect(prompt, contains('Current block: hypertrophy, week 2 of 5'));
    expect(prompt, contains('Weekly target: 3 workouts'));
    expect(prompt, contains('Bodyweight change over the last 4 weeks: +0.6 kg'));
    expect(prompt, contains('Training day targets: 2900 kcal'));
    expect(prompt, contains('Rest day targets: 2600 kcal'));
    expect(prompt, contains('2026-11-17: Football, hard, 90 min'));
    expect(prompt, contains('football, Wednesday, 90 min'));
    expect(prompt, contains('This week: 2 sessions, 6 working sets'));
    expect(prompt, contains('Last week: 3 sessions, 30 working sets, 15200 kg volume'));
    expect(prompt, contains('chest: 2 sets (target 12)'));
    for (final e in brief.exercises) {
      expect(prompt, contains('- ${e.id} | ${e.name} | ${e.muscle} | ${e.equipment}'));
    }
    expect(prompt, contains(brief.muscles.join(', ')));
    for (final k in weeklyReviewKinds) {
      expect(prompt, contains('"kind": "$k"'));
    }
    expect(prompt, contains('at most 5'));
    expect(prompt, contains('at most 2 weekly sets'));
    expect(prompt, contains('at most 200 kcal'));
    expect(prompt, contains('exactly one JSON object inside one ```json code block'));
  });

  test('the example reply is valid JSON with the four kinds', () {
    final start = prompt.lastIndexOf('```json') + '```json'.length;
    final end = prompt.lastIndexOf('```');
    final json = jsonDecode(prompt.substring(start, end)) as Map<String, dynamic>;
    expect(json.keys, containsAll(['summary', 'wentWell', 'improve', 'nextWeek', 'suggestions']));
    expect([for (final s in json['suggestions'] as List) s['kind']], weeklyReviewKinds);
  });

  test('a week with nothing logged still lists the sections', () {
    final empty = buildWeeklyReviewPrompt(const WeeklyReviewBrief(
      from: '2026-11-16',
      to: '2026-11-22',
      person: ReviewPerson(),
      days: [ReviewFoodDay(day: '2026-11-16')],
      sessions: [],
      sports: [],
      totals: ReviewTotals(sessions: 0, sets: 0, volumeKg: 0),
      exercises: [],
      muscles: [],
    ));
    expect(empty, contains('No workouts logged.'));
    expect(empty, contains('Last week: nothing logged.'));
    expect(empty, contains('No sport sessions logged.'));
    expect(empty, contains('Weigh-ins this week: none'));
    expect(empty, contains('2026-11-16: nothing logged'));
  });

  test('deterministic: the same brief gives the same text, and the builder reads no clock', () {
    expect(buildWeeklyReviewPrompt(sampleBrief()), prompt);
    for (final f in ['review_prompt.dart', 'review_brief.dart']) {
      final src = File('lib/coach/review/$f').readAsStringSync();
      expect(src, isNot(contains('DateTime.now')), reason: f);
      expect(src, isNot(contains("import 'package:flutter")), reason: f);
    }
  });
}
