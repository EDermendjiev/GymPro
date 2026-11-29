// SPDX-License-Identifier: GPL-3.0-only
// Reading the AI's weekly review reply.
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/review/review_reply.dart';

const _json = '''{
  "summary": "Two sessions, protein low.",
  "wentWell": ["Bench press up"],
  "improve": ["Protein", "Sleep"],
  "nextWeek": ["Log every meal"],
  "suggestions": [
    {"kind": "volume_change", "muscle": "chest", "setsDelta": 2, "reason": "Below target {sic}"},
    {"kind": "calorie_adjust", "toKcal": 3000, "reason": "Slow gain"}
  ]
}''';

void _expectRead(WeeklyReviewReply r) {
  expect(r.error, isNull);
  expect(r.ok, isTrue);
  expect(r.summary, 'Two sessions, protein low.');
  expect(r.wentWell, ['Bench press up']);
  expect(r.improve, ['Protein', 'Sleep']);
  expect(r.nextWeek, ['Log every meal']);
  expect(r.suggestions, hasLength(2));
  expect(r.suggestions.first['kind'], 'volume_change');
  expect(r.suggestions.first['reason'], 'Below target {sic}');
}

void main() {
  test('a clean ```json block', () => _expectRead(parseWeeklyReview('```json\n$_json\n```')));

  test('text before and after the block', () {
    _expectRead(parseWeeklyReview('Here is your review:\n\n```json\n$_json\n```\n\nGood luck next week!'));
  });

  test('bare JSON without a fence, and Windows line ends', () {
    _expectRead(parseWeeklyReview(_json));
    _expectRead(parseWeeklyReview(_json.replaceAll('\n', '\r\n')));
  });

  test('a plain fence without the json tag', () => _expectRead(parseWeeklyReview('```\n$_json\n```')));

  test('more than five suggestions: the first five are kept', () {
    final many = [for (var i = 0; i < 7; i++) '{"kind": "deload", "muscles": null, "reason": "r$i"}'].join(', ');
    final r = parseWeeklyReview('{"summary": "s", "suggestions": [$many]}');
    expect(r.suggestions, hasLength(5));
    expect(r.suggestions.last['reason'], 'r4');
  });

  test('a block cut off part way → truncated', () {
    final cut = '```json\n${_json.substring(0, _json.length ~/ 2)}';
    expect(parseWeeklyReview(cut).error, WeeklyReviewError.truncated);
    expect(parseWeeklyReview(cut).ok, isFalse);
  });

  test('not JSON → malformed', () {
    expect(parseWeeklyReview('Sorry, I cannot help with that.').error, WeeklyReviewError.malformed);
    expect(parseWeeklyReview('{summary: nope}').error, WeeklyReviewError.malformed);
    expect(parseWeeklyReview('').error, WeeklyReviewError.malformed);
  });

  test('wrong field types read as empty, not as an error; suggestions that are not objects are dropped', () {
    final r = parseWeeklyReview(
        '{"summary": 3, "wentWell": "x", "improve": [1, "Sleep", ""], "suggestions": ["swap", {"kind": "deload"}]}');
    expect(r.ok, isTrue);
    expect(r.summary, '');
    expect(r.wentWell, isEmpty);
    expect(r.improve, ['Sleep']);
    expect(r.nextWeek, isEmpty);
    expect(r.suggestions, [
      {'kind': 'deload'},
    ]);
  });

  test('the retry sentence asks for the JSON only', () {
    expect(weeklyReviewRetrySentence, contains('```json'));
    expect(weeklyReviewRetrySentence, contains('ONLY the JSON object'));
  });
}
