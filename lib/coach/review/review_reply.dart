// SPDX-License-Identifier: GPL-3.0-only
// Reads the AI's weekly review reply: one JSON object, found even with text or a code fence around it.
import 'dart:convert';

import 'review_prompt.dart' show weeklyReviewMaxSuggestions;

/// Why a reply could not be read.
enum WeeklyReviewError {
  /// No JSON object, or one that is not valid JSON.
  malformed,

  /// The object starts but never ends: the reply was cut off.
  truncated,
}

/// What a reply says. Sections the reply leaves out, or gives in the wrong form, are empty.
final class WeeklyReviewReply {
  const WeeklyReviewReply({
    this.summary = '',
    this.wentWell = const [],
    this.improve = const [],
    this.nextWeek = const [],
    this.suggestions = const [],
    this.error,
  });

  const WeeklyReviewReply.failed(WeeklyReviewError this.error)
      : summary = '',
        wentWell = const [],
        improve = const [],
        nextWeek = const [],
        suggestions = const [];

  final String summary;
  final List<String> wentWell, improve, nextWeek;

  /// The suggestions as the AI wrote them, at most [weeklyReviewMaxSuggestions]; checked later.
  final List<Map<String, dynamic>> suggestions;
  final WeeklyReviewError? error;

  bool get ok => error == null;
}

/// The message to send the AI when its reply could not be read.
const weeklyReviewRetrySentence =
    'Send your last answer again as ONLY the JSON object, inside one ```json code block, using exactly the format from my first message. No text before it and none after it.';

/// Reads [raw], the reply pasted from the AI.
WeeklyReviewReply parseWeeklyReview(String raw) {
  final text = _fenced(raw.replaceAll('\r\n', '\n'));
  final start = text.indexOf('{');
  if (start < 0) return const WeeklyReviewReply.failed(WeeklyReviewError.malformed);
  final end = _matchingBrace(text, start);
  if (end < 0) return const WeeklyReviewReply.failed(WeeklyReviewError.truncated);
  final Object? json;
  try {
    json = jsonDecode(text.substring(start, end + 1));
  } on FormatException {
    return const WeeklyReviewReply.failed(WeeklyReviewError.malformed);
  }
  if (json is! Map<String, dynamic>) return const WeeklyReviewReply.failed(WeeklyReviewError.malformed);
  List<String> texts(Object? v) => [
        if (v is List)
          for (final x in v)
            if (x is String && x.trim().isNotEmpty) x.trim(),
      ];
  final s = json['summary'];
  return WeeklyReviewReply(
    summary: s is String ? s.trim() : '',
    wentWell: texts(json['wentWell']),
    improve: texts(json['improve']),
    nextWeek: texts(json['nextWeek']),
    suggestions: [
      if (json['suggestions'] is List)
        for (final x in json['suggestions'] as List)
          if (x is Map<String, dynamic>) x,
    ].take(weeklyReviewMaxSuggestions).toList(),
  );
}

/// The inside of the first ```json fence (or of the first plain fence), to its end or to the end of the text when
/// the reply stops inside it. Without a fence, the whole text.
String _fenced(String text) {
  final lower = text.toLowerCase();
  var at = lower.indexOf('```json');
  var skip = 7;
  if (at < 0) {
    at = lower.indexOf('```');
    skip = 3;
  }
  if (at < 0) return text;
  final from = at + skip;
  final close = text.indexOf('```', from);
  final inside = close < 0 ? text.substring(from) : text.substring(from, close);
  // A fence with no object in it (for example an example the AI quoted first) falls back to the whole text.
  return inside.contains('{') ? inside : text;
}

/// The index of the brace that closes the one at [start], skipping braces inside strings; -1 when it never closes.
int _matchingBrace(String text, int start) {
  var depth = 0;
  var inString = false;
  for (var i = start; i < text.length; i++) {
    final c = text[i];
    if (inString) {
      if (c == r'\') {
        i++;
      } else if (c == '"') {
        inString = false;
      }
      continue;
    }
    if (c == '"') {
      inString = true;
    } else if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}
