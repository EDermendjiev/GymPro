// SPDX-License-Identifier: GPL-3.0-only
// The weekly review's suggestions, checked before they become proposals: ids that exist, muscles that are known,
// changes within the coach's own limits, and the module that owns the change switched on. What fails stays text,
// with the reason.
import '../facade.dart';
import '../model/coach_recovery.dart';

/// Where proposals made from a weekly review come from (the record's `source`).
const coachWeeklyReviewSource = 'weekly_review';

/// What the checks need to know about the user's plan and targets.
final class ReviewContext {
  const ReviewContext({
    required this.planExerciseIds,
    required this.usableExerciseIds,
    this.exerciseNames = const {},
    required this.muscles,
    required this.weeklyTargets,
    required this.kcal,
    required this.kcalFloor,
    required this.deloadThisWeek,
    required this.nextWeekStart,
    required this.expiresOn,
    required this.planOn,
    required this.nutritionOn,
  });

  /// The exercises in the current plan, and those the user can do (fits their equipment, not archived).
  final Set<String> planExerciseIds, usableExerciseIds;

  /// Exercise names by id, for the titles.
  final Map<String, String> exerciseNames;

  /// The muscle names a suggestion may use.
  final Set<String> muscles;

  /// The coach's weekly set target per muscle name.
  final Map<String, double> weeklyTargets;

  /// The daily calories now, and the lowest the coach accepts; null while the coach sets no calories.
  final int? kcal, kcalFloor;

  /// Whether a deload runs this week or is planned for the next.
  final bool deloadThisWeek;

  /// Whether the plan module (swaps, volume, deloads) and the nutrition module (calories) are on.
  final bool planOn, nutritionOn;

  /// The first day of the coming week, and the day the proposals expire (its last day); ISO days.
  final String nextWeekStart, expiresOn;
}

/// One suggestion after the checks.
sealed class CheckedSuggestion {
  const CheckedSuggestion(this.reason);

  /// The AI's reason.
  final String reason;
}

/// A suggestion that passed: [proposal] is the record to store (kind, title, rationale, payload, expiresOn, source).
final class AcceptedSuggestion extends CheckedSuggestion {
  const AcceptedSuggestion(super.reason, this.proposal);
  final Map<String, dynamic> proposal;

  String get title => proposal['title'] as String;
}

/// A suggestion that failed: [text] says what it asked for, [why] why it is not applied.
final class RejectedSuggestion extends CheckedSuggestion {
  const RejectedSuggestion(super.reason, this.text, this.why);
  final String text, why;
}

/// Checks each of [raw] (the reply's suggestions, as the AI wrote them) against [c].
List<CheckedSuggestion> checkSuggestions(List<Map<String, dynamic>> raw, ReviewContext c) =>
    [for (final s in raw) _check(s, c)];

CheckedSuggestion _check(Map<String, dynamic> s, ReviewContext c) {
  final kind = s['kind'];
  final reason = s['reason'] is String ? (s['reason'] as String).trim() : '';
  RejectedSuggestion no(String text, String why) => RejectedSuggestion(reason, text, why);
  CheckedSuggestion yes(CoachProposalKind kind, String title, Map<String, dynamic> payload) {
    if (!CoachFacade.validProposal(kind, payload)) return no(title, 'not a valid change');
    return AcceptedSuggestion(reason, {
      'kind': kind.wire,
      'title': title,
      'rationale': reason,
      'payload': payload,
      'expiresOn': c.expiresOn,
      'source': coachWeeklyReviewSource,
    });
  }

  final limits = CoachFacade.reviewLimits;
  switch (kind) {
    case 'exercise_swap':
      final from = s['from'], to = s['to'];
      final text = 'Swap ${_name(c, from)} for ${_name(c, to)}';
      if (!c.planOn) return no(text, 'plan coaching is off');
      if (from is! String || to is! String) return no(text, 'it names no exercise');
      if (!c.planExerciseIds.contains(from)) return no(text, '${_name(c, from)} is not in your plan');
      if (!c.usableExerciseIds.contains(to)) return no(text, '${_name(c, to)} is not an exercise you can do');
      if (from == to) return no(text, 'it swaps an exercise for itself');
      return yes(CoachProposalKind.exerciseSwap, text, {
        'plannedExerciseIds': [from],
        'fromExerciseId': from,
        'toExerciseId': to,
        'reason': reason,
      });
    case 'volume_change':
      final muscle = s['muscle'], delta = s['setsDelta'];
      final d = delta is num && delta == delta.roundToDouble() ? delta.toInt() : null;
      final text = d == null
          ? 'Change the sets for ${_muscle(muscle)}'
          : '${d > 0 ? 'Add' : 'Remove'} ${d.abs()} set${d.abs() == 1 ? '' : 's'} ${d > 0 ? 'for' : 'from'} ${_muscle(muscle)}';
      if (!c.planOn) return no(text, 'plan coaching is off');
      if (muscle is! String || !c.muscles.contains(muscle) || !c.weeklyTargets.containsKey(muscle)) {
        return no(text, '${_muscle(muscle)} is not a muscle the coach tracks');
      }
      if (d == null || d == 0) return no(text, 'it names no whole number of sets');
      if (d.abs() > limits.setsStep) return no(text, 'more than ${limits.setsStep} sets at once');
      final from = c.weeklyTargets[muscle]!;
      final to = from + d;
      if (to < limits.minSets) return no(text, 'below ${_n(limits.minSets)} weekly sets');
      if (to > limits.maxSets) return no(text, 'above ${_n(limits.maxSets)} weekly sets');
      return yes(CoachProposalKind.volumeChange, text, {
        'changes': [
          {'muscle': muscle, 'from': from, 'to': to},
        ],
      });
    case 'calorie_adjust':
      final raw = s['toKcal'];
      final to = raw is num ? raw.round() : null;
      final text = to == null ? 'Change the calories' : 'Calories to $to kcal';
      if (!c.nutritionOn || c.kcal == null) return no(text, 'nutrition coaching is off');
      if (to == null) return no(text, 'it names no calories');
      final step = (to - c.kcal!).abs();
      if (step == 0) return no(text, 'the calories are already ${c.kcal} kcal');
      if (step > limits.kcalStep) return no(text, 'more than ${limits.kcalStep} kcal at once');
      if (c.kcalFloor != null && to < c.kcalFloor!) return no(text, 'below the safe minimum of ${c.kcalFloor} kcal');
      return yes(CoachProposalKind.calorieAdjust, text, {'fromKcal': c.kcal, 'toKcal': to, 'reason': reason});
    case 'deload':
      final muscles = s['muscles'];
      final list = muscles is List ? [for (final m in muscles) m] : null;
      final text = list == null || list.isEmpty
          ? 'Deload next week'
          : 'Deload ${list.map(_muscle).join(', ')} next week';
      if (!c.planOn) return no(text, 'plan coaching is off');
      if (c.deloadThisWeek) return no(text, 'a deload is already running or planned');
      if (muscles != null && list == null) return no(text, 'it names no muscles');
      if (list == null || list.isEmpty) {
        return yes(CoachProposalKind.standardDeload, text, {
          'weekStart': c.nextWeekStart,
          'setCutPct': CoachFacade.reviewDeloadCut.standard,
          'mode': 'sets',
        });
      }
      final unknown = [for (final m in list) if (m is! String || !c.muscles.contains(m)) m];
      if (unknown.isNotEmpty) return no(text, '${unknown.map(_muscle).join(', ')} is not a muscle the coach tracks');
      return yes(CoachProposalKind.targetedDeload, text, {
        'weekStart': c.nextWeekStart,
        'muscles': [...list.cast<String>()],
        'removeExerciseIds': <String>[],
        'reduceSetsPct': CoachFacade.reviewDeloadCut.targeted,
      });
    default:
      return no(kind is String ? kind : 'A change', 'the app cannot make this kind of change');
  }
}

String _name(ReviewContext c, Object? id) => id is String ? c.exerciseNames[id] ?? id : 'an exercise';

String _muscle(Object? m) => m is String ? m.replaceAll('_', ' ') : 'a muscle';

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
