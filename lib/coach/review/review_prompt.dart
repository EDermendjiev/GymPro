// SPDX-License-Identifier: GPL-3.0-only
// The weekly review prompt: the week as plain text, one line per set and per food entry, then the reply format.
// The text is English and depends only on the brief, so the same week always gives the same prompt.
import 'review_brief.dart';

/// The suggestion kinds the reply may use.
const weeklyReviewKinds = ['exercise_swap', 'volume_change', 'calorie_adjust', 'deload'];

/// The most suggestions the app reads from a reply.
const weeklyReviewMaxSuggestions = 5;

/// The prompt to paste into an AI chat for [b].
String buildWeeklyReviewPrompt(WeeklyReviewBrief b) {
  final p = b.person;
  final swapFrom = b.exercises.isNotEmpty ? b.exercises.first.id : 'bench_press';
  final swapTo = b.exercises.length > 1 ? b.exercises[1].id : 'incline_db_press';
  final muscle = b.muscles.isNotEmpty ? b.muscles.first : 'chest';
  final kcal = (p.targets?.kcal ?? 2500) + 100;
  final lines = <String>[
    'You are reviewing one week of my training and nutrition, logged in an offline fitness app. A program, not a person, will read your reply, so the format at the end is strict.',
    '',
    'TASK',
    '- Review the week from ${b.from} to ${b.to}: what went well, what to improve, and what to do next week.',
    '- Use only the data below. Do not guess numbers that are not there. Be specific and quote the numbers you base a point on.',
    '- You may suggest at most $weeklyReviewMaxSuggestions changes, only of these kinds: ${weeklyReviewKinds.join(', ')}. Suggest a change only when the data supports it; none is fine.',
    '- Exercise ids must come from the list "EXERCISES I CAN DO". Muscle names must come from this list: ${b.muscles.join(', ')}.',
    if (b.maxSetsStep != null) '- A volume change adds or removes at most ${b.maxSetsStep} weekly sets for one muscle.',
    if (b.maxKcalStep != null) '- A calorie change moves the daily calories by at most ${b.maxKcalStep} kcal.',
    '- Never give weight or rep targets: the app sets loads itself.',
    '',
    'ABOUT ME',
    if (p.sex != null) '- Sex: ${p.sex}',
    if (p.age != null) '- Age: ${p.age}',
    if (p.heightCm != null) '- Height: ${_n(p.heightCm!)} cm',
    if (p.weightKg != null) '- Bodyweight: ${_n(p.weightKg!)} kg',
    '- Weigh-ins this week: ${p.weighIns.isEmpty ? 'none' : p.weighIns.map((w) => '${w.$1} ${_n(w.$2)} kg').join(', ')}',
    if (p.trend4wKg != null) '- Bodyweight change over the last 4 weeks: ${_signed(p.trend4wKg!)} kg',
    if (p.weeklyTargetKg != null) '- Target bodyweight change: ${_signed(p.weeklyTargetKg!)} kg per week',
    for (final e in p.answers.entries) '- ${e.key}: ${e.value}',
    '',
    'PLAN AND TARGETS',
    if (p.goal != null) '- Goal: ${p.goal}',
    if (p.status != null) '- Training status: ${p.status}',
    if (p.block != null) '- Current block: ${p.block!.kind}, week ${p.block!.week} of ${p.block!.weeks}',
    if (p.phase != null) '- Nutrition phase: ${p.phase}',
    if (p.targets != null) '- ${p.restTargets == null ? 'Daily' : 'Training day'} targets: ${_macros(p.targets!)}',
    if (p.restTargets != null) '- Rest day targets: ${_macros(p.restTargets!)}',
    '- Weekly sports: ${p.plannedSports.isEmpty ? 'none' : p.plannedSports.join('; ')}',
    '',
    'TRAINING SESSIONS',
    if (b.sessions.isEmpty) '- No workouts logged.',
    for (final s in b.sessions) ..._session(s),
    '',
    'TOTALS VS TARGETS',
    ..._totals('This week', b.totals),
    if (b.previousTotals != null) ..._totals('Last week', b.previousTotals!) else '- Last week: nothing logged.',
    '',
    'NUTRITION BY DAY',
    for (final d in b.days) ..._foodDay(d),
    '',
    'SPORT',
    if (b.sports.isEmpty) '- No sport sessions logged.',
    for (final s in b.sports) '- ${s.day}: ${s.sport}, ${s.intensity}, ${s.minutes} min',
    '',
    'EXERCISES I CAN DO (id | name | primary muscle | equipment)',
    for (final e in b.exercises) '- ${e.id} | ${e.name} | ${e.muscle} | ${e.equipment}',
    '',
    'REPLY FORMAT (follow every rule)',
    '1. Reply with exactly one JSON object inside one ```json code block. Nothing before it and nothing after it.',
    '2. Use exactly the keys of the example. "summary" is two or three sentences. "wentWell", "improve" and "nextWeek" are lists of short points.',
    '3. "suggestions" holds at most $weeklyReviewMaxSuggestions entries, each one of these shapes:',
    '   {"kind": "exercise_swap", "from": <exercise id now in my plan>, "to": <exercise id from the list>, "reason": <text>}',
    '   {"kind": "volume_change", "muscle": <muscle name>, "setsDelta": <whole number of weekly sets, + or ->, "reason": <text>}',
    '   {"kind": "calorie_adjust", "toKcal": <new daily calories, whole number>, "reason": <text>}',
    '   {"kind": "deload", "muscles": <list of muscle names, or null for a full deload>, "reason": <text>}',
    '4. Plain JSON numbers, no units and no quotes around numbers. Check that the JSON is valid before you reply.',
    '',
    'EXAMPLE OF A VALID REPLY (the content is only an illustration)',
    '```json',
    '{',
    '  "summary": "Two of three planned sessions done. Protein was low on every logged day.",',
    '  "wentWell": ["Bench press went up to 80 kg for 8"],',
    '  "improve": ["Protein averaged 51 g against a 160 g target"],',
    '  "nextWeek": ["Log every meal", "Do all three sessions"],',
    '  "suggestions": [',
    '    {"kind": "exercise_swap", "from": "$swapFrom", "to": "$swapTo", "reason": "Shoulder tightness on the flat press"},',
    '    {"kind": "volume_change", "muscle": "$muscle", "setsDelta": 2, "reason": "Below its weekly target"},',
    '    {"kind": "calorie_adjust", "toKcal": $kcal, "reason": "Bodyweight is rising slower than the target"},',
    '    {"kind": "deload", "muscles": null, "reason": "Effort high and reps falling on every lift"}',
    '  ]',
    '}',
    '```',
  ];
  return lines.join('\n');
}

List<String> _session(ReviewSession s) => [
      '- ${s.day}: ${s.routine}, ${s.minutes} min'
          '${s.sleep != null ? ', sleep ${s.sleep}/5' : ''}${s.energy != null ? ', energy ${s.energy}/5' : ''}',
      if (s.note != null && s.note!.trim().isNotEmpty) '  Note: ${_oneLine(s.note!)}',
      for (final e in s.exercises) ...[
        '  ${e.name} (${e.id})',
        for (var i = 0; i < e.sets.length; i++) '    ${i + 1}. ${_set(e.sets[i])}',
      ],
      if (s.prs.isNotEmpty) '  Records: ${s.prs.join('; ')}',
    ];

String _set(ReviewSet s) {
  final type = switch (s.type) {
    'normal' => '',
    'warmup' => 'warm-up ',
    'restPause' => 'rest-pause ',
    final t => '$t ',
  };
  if (!s.done) return '$type${_n(s.kg)} kg × — skipped';
  return '$type${_n(s.kg)} kg × ${s.reps}${s.effort != null ? ', RPE ${_n(s.effort!)}' : ''}';
}

List<String> _totals(String label, ReviewTotals t) => [
      '- $label: ${t.sessions} sessions, ${t.sets} working sets, ${_n(t.volumeKg)} kg volume',
      for (final m in {...t.targetsPerMuscle.keys, ...t.setsPerMuscle.keys})
        '  $m: ${_n(t.setsPerMuscle[m] ?? 0)} sets'
            '${t.targetsPerMuscle[m] != null ? ' (target ${_n(t.targetsPerMuscle[m]!)})' : ''}',
    ];

List<String> _foodDay(ReviewFoodDay d) {
  final kind = d.trainingDay == null ? '' : (d.trainingDay! ? ' (training day)' : ' (rest day)');
  if (d.empty) return ['- ${d.day}$kind: nothing logged'];
  return [
    '- ${d.day}$kind: ${d.kcal} kcal, ${d.protein} g protein, ${d.carbs} g carbs, ${d.fat} g fat'
        '${d.goals != null ? ' (goal ${_macros(d.goals!)})' : ''}',
    for (final f in d.foods)
      '  ${f.meal}: ${f.name}${f.grams != null ? ', ${_n(f.grams!)} g' : ''}: ${f.kcal} kcal, '
          '${_n(f.protein)} g protein, ${_n(f.carbs)} g carbs, ${_n(f.fat)} g fat',
    '  Water: ${d.waterMl} ml',
    if (d.supplements.isNotEmpty) '  Supplements: ${d.supplements.join(', ')}',
    if (d.fastHours != null) '  Fast: ${_n(d.fastHours!)} h',
  ];
}

String _macros(ReviewMacros m) => '${m.kcal} kcal, ${m.protein} g protein, ${m.carbs} g carbs, ${m.fat} g fat';

/// A number without a trailing `.0`, else with one decimal.
String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String _signed(double v) => '${v > 0 ? '+' : ''}${_n(v)}';

String _oneLine(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');
