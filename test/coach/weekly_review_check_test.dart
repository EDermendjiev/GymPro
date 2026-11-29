// SPDX-License-Identifier: GPL-3.0-only
// The weekly review's suggestions: what passes becomes a proposal record, what fails says why.
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/facade.dart';
import 'package:gymmane/coach/model/coach_recovery.dart';
import 'package:gymmane/coach/review/review_suggestions.dart';

ReviewContext _ctx({bool planOn = true, bool nutritionOn = true, bool deload = false, int? kcal = 2800}) =>
    ReviewContext(
      planExerciseIds: const {'bench_press', 'barbell_row'},
      usableExerciseIds: const {'bench_press', 'barbell_row', 'incline_db_press'},
      exerciseNames: const {'bench_press': 'Bench press', 'incline_db_press': 'Incline dumbbell press'},
      muscles: const {'chest', 'back', 'quads', 'side_delts'},
      weeklyTargets: const {'chest': 12, 'back': 29, 'quads': 5},
      kcal: kcal,
      kcalFloor: 2000,
      deloadThisWeek: deload,
      nextWeekStart: '2026-11-23',
      expiresOn: '2026-11-29',
      planOn: planOn,
      nutritionOn: nutritionOn,
    );

CheckedSuggestion _one(Map<String, dynamic> s, [ReviewContext? c]) => checkSuggestions([s], c ?? _ctx()).single;

String _why(Map<String, dynamic> s, [ReviewContext? c]) {
  final r = _one(s, c);
  expect(r, isA<RejectedSuggestion>(), reason: '$s');
  return (r as RejectedSuggestion).why;
}

Map<String, dynamic> _proposal(Map<String, dynamic> s, [ReviewContext? c]) {
  final r = _one(s, c);
  expect(r, isA<AcceptedSuggestion>(), reason: r is RejectedSuggestion ? r.why : '');
  return (r as AcceptedSuggestion).proposal;
}

const _swap = {'kind': 'exercise_swap', 'from': 'bench_press', 'to': 'incline_db_press', 'reason': 'Shoulder'};
const _volume = {'kind': 'volume_change', 'muscle': 'chest', 'setsDelta': 2, 'reason': 'Below target'};
const _kcal = {'kind': 'calorie_adjust', 'toKcal': 2950, 'reason': 'Slow gain'};
const _deload = {'kind': 'deload', 'muscles': null, 'reason': 'Tired'};

void main() {
  test('a valid swap becomes an exercise_swap record', () {
    final p = _proposal(_swap);
    expect(p['kind'], 'exercise_swap');
    expect(p['title'], 'Swap Bench press for Incline dumbbell press');
    expect(p['rationale'], 'Shoulder');
    expect(p['source'], coachWeeklyReviewSource);
    expect(p['expiresOn'], '2026-11-29');
    expect(p['payload'], {
      'plannedExerciseIds': ['bench_press'],
      'fromExerciseId': 'bench_press',
      'toExerciseId': 'incline_db_press',
      'reason': 'Shoulder',
    });
  });

  test('a swap with an unknown id, one not in the plan or one that cannot be done is not applied', () {
    expect(_why({..._swap, 'to': 'moon_press'}), contains('not an exercise you can do'));
    expect(_why({..._swap, 'from': 'incline_db_press', 'to': 'bench_press'}), contains('not in your plan'));
    expect(_why({..._swap, 'from': 'nope'}), contains('not in your plan'));
    expect(_why({..._swap, 'to': 'bench_press'}), contains('itself'));
    expect(_why({..._swap, 'to': 3}), contains('no exercise'));
  });

  test('volume: a valid change, then too big a step, out of bounds, an unknown muscle', () {
    final p = _proposal(_volume);
    expect(p['title'], 'Add 2 sets for chest');
    expect(p['payload'], {
      'changes': [
        {'muscle': 'chest', 'from': 12.0, 'to': 14.0},
      ],
    });
    expect(_proposal({..._volume, 'setsDelta': -1})['title'], 'Remove 1 set from chest');
    expect(_why({..._volume, 'setsDelta': 3}), contains('more than 2 sets'));
    expect(_why({..._volume, 'setsDelta': -3}), contains('more than 2 sets'));
    expect(_why({..._volume, 'muscle': 'quads', 'setsDelta': -2}), contains('below 4'));
    expect(_why({..._volume, 'muscle': 'back', 'setsDelta': 2}), contains('above 30'));
    expect(_why({..._volume, 'muscle': 'neck'}), contains('not a muscle the coach tracks'));
    expect(_why({..._volume, 'muscle': 'side_delts'}), contains('not a muscle the coach tracks')); // no target
    expect(_why({..._volume, 'setsDelta': 1.5}), contains('no whole number'));
    expect(_why({..._volume, 'setsDelta': 0}), contains('no whole number'));
  });

  test('calories: a valid change, then too big a step and below the floor', () {
    final p = _proposal(_kcal);
    expect(p['title'], 'Calories to 2950 kcal');
    expect(p['payload'], {'fromKcal': 2800, 'toKcal': 2950, 'reason': 'Slow gain'});
    expect(_why({..._kcal, 'toKcal': 3050}), contains('more than 200 kcal'));
    expect(_why({..._kcal, 'toKcal': 1900}, _ctx(kcal: 2050)), contains('below the safe minimum of 2000 kcal'));
    expect(_why({..._kcal, 'toKcal': 2800}), contains('already'));
    expect(_why({..._kcal, 'toKcal': 'lots'}), contains('no calories'));
  });

  test('deload: whole week, targeted, and not while one runs', () {
    final p = _proposal(_deload);
    expect(p['kind'], 'standard_deload');
    expect(p['title'], 'Deload next week');
    expect(p['payload'], {'weekStart': '2026-11-23', 'setCutPct': 0.4, 'mode': 'sets'});
    final t = _proposal({..._deload, 'muscles': ['chest', 'side_delts']});
    expect(t['kind'], 'targeted_deload');
    expect(t['title'], 'Deload chest, side delts next week');
    expect((t['payload'] as Map)['muscles'], ['chest', 'side_delts']);
    expect(_why(_deload, _ctx(deload: true)), contains('already running or planned'));
    expect(_why({..._deload, 'muscles': ['chest', 'neck']}), contains('neck is not a muscle'));
    expect(_why({..._deload, 'muscles': 'chest'}), contains('no muscles'));
  });

  test('plan coaching off: swaps, volume and deloads are not applied; nutrition off: calories', () {
    final off = _ctx(planOn: false);
    for (final s in [_swap, _volume, _deload]) {
      expect(_why(s, off), 'plan coaching is off');
    }
    expect(_proposal(_kcal, off)['kind'], 'calorie_adjust');
    expect(_why(_kcal, _ctx(nutritionOn: false)), 'nutrition coaching is off');
    expect(_why(_kcal, _ctx(kcal: null)), 'nutrition coaching is off');
    expect(_proposal(_swap, _ctx(nutritionOn: false))['kind'], 'exercise_swap');
  });

  test('an unknown kind is not applied', () {
    expect(_why({'kind': 'set_weight', 'kg': 100}), contains('cannot make this kind of change'));
    expect(_why({'reason': 'x'}), contains('cannot make this kind of change'));
  });

  test('every accepted payload passes the coach\'s own check, and the reason travels', () {
    final all = checkSuggestions([
      _swap,
      _volume,
      _kcal,
      _deload,
      {..._deload, 'muscles': ['quads']},
    ], _ctx());
    expect(all.whereType<AcceptedSuggestion>(), hasLength(5));
    for (final a in all.whereType<AcceptedSuggestion>()) {
      final kind = CoachProposalKind.fromWire(a.proposal['kind'])!;
      expect(CoachFacade.validProposal(kind, a.proposal['payload'] as Map<String, dynamic>), isTrue, reason: '$kind');
      expect(a.reason, isNotEmpty);
    }
  });
}
