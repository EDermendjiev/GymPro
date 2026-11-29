// SPDX-License-Identifier: GPL-3.0-only
// Saved weekly reviews (`coach.weeklyReviews`): one record per week, newest kept, and the review types under the
// Coach names the barrel exports.
import 'review_prompt.dart';
import 'review_reply.dart';
import 'review_suggestions.dart';

typedef CoachReviewReply = WeeklyReviewReply;
typedef CoachReviewError = WeeklyReviewError;
typedef CoachReviewContext = ReviewContext;
typedef CoachCheckedSuggestion = CheckedSuggestion;
typedef CoachAcceptedSuggestion = AcceptedSuggestion;
typedef CoachRejectedSuggestion = RejectedSuggestion;

/// The message to send the AI when its reply could not be read.
const coachReviewRetrySentence = weeklyReviewRetrySentence;

/// Reads the AI's reply.
CoachReviewReply coachParseReview(String raw) => parseWeeklyReview(raw);

/// Checks the suggestions of [reply] against [c].
List<CoachCheckedSuggestion> coachCheckSuggestions(CoachReviewReply reply, CoachReviewContext c) =>
    checkSuggestions(reply.suggestions, c);

/// The most suggestions a review keeps.
const coachReviewMaxSuggestions = weeklyReviewMaxSuggestions;

/// The number of saved reviews kept: half a year of weeks.
const coachReviewsKept = 26;

/// One saved review.
final class CoachWeeklyReview {
  CoachWeeklyReview._(this.record);

  /// The review in [record], or null when it has no week.
  static CoachWeeklyReview? read(Map<String, dynamic> record) =>
      record['weekStart'] is String && record['weekEnd'] is String ? CoachWeeklyReview._(record) : null;

  /// The stored record.
  final Map<String, dynamic> record;

  /// The first and the last day of the week reviewed, and the day it was saved (ISO days).
  String get weekStart => record['weekStart'] as String;
  String get weekEnd => record['weekEnd'] as String;
  String get savedOn => _text(record['savedOn']);

  String get summary => _text(record['summary']);
  List<String> get wentWell => _texts(record['wentWell']);
  List<String> get improve => _texts(record['improve']);
  List<String> get nextWeek => _texts(record['nextWeek']);

  /// The proposals the review added.
  List<String> get proposalIds => _texts(record['proposalIds']);

  /// The suggestions that were not applied: what each asked for and why not.
  List<({String text, String why})> get rejected => [
        if (record['rejected'] is List)
          for (final r in record['rejected'] as List)
            if (r is Map && r['text'] is String) (text: r['text'] as String, why: _text(r['why'])),
      ];

  /// The record for a review of [weekStart]–[weekEnd] saved on [savedOn].
  static Map<String, dynamic> recordOf(
    CoachReviewReply reply, {
    required String weekStart,
    required String weekEnd,
    required String savedOn,
    required List<String> proposalIds,
    required List<CoachRejectedSuggestion> rejected,
  }) =>
      {
        'weekStart': weekStart,
        'weekEnd': weekEnd,
        'savedOn': savedOn,
        'summary': reply.summary,
        'wentWell': [...reply.wentWell],
        'improve': [...reply.improve],
        'nextWeek': [...reply.nextWeek],
        'proposalIds': [...proposalIds],
        'rejected': [
          for (final r in rejected) {'text': r.text, 'why': r.why},
        ],
      };

  /// [records] with [record] in place of the review of the same week, newest week last, the oldest beyond
  /// [coachReviewsKept] dropped.
  static List<Map<String, dynamic>> upsert(List<Map<String, dynamic>> records, Map<String, dynamic> record) {
    final out = [
      for (final r in records)
        if (r['weekStart'] != record['weekStart']) r,
      record,
    ]..sort((a, b) => '${a['weekStart']}'.compareTo('${b['weekStart']}'));
    return out.length > coachReviewsKept ? out.sublist(out.length - coachReviewsKept) : out;
  }
}

String _text(Object? v) => v is String ? v : '';

List<String> _texts(Object? v) => [
      if (v is List)
        for (final x in v)
          if (x is String) x,
    ];
