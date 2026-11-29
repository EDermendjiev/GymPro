// SPDX-License-Identifier: GPL-3.0-only
// The weekly review sheet at phone width: copy the prompt, read a reply, save it; a broken reply offers the fix.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/coach.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/ui_kit.dart' show sentenceCase;
import 'package:shared_preferences/shared_preferences.dart';

String _reply() => '''Here you go:
```json
${jsonEncode({
      'summary': 'Two sessions and steady bench progress.',
      'wentWell': ['Bench press up 2.5 kg'],
      'improve': ['Protein was low'],
      'nextWeek': ['Hit all four sessions'],
      'suggestions': [
        {'kind': 'deload', 'muscles': null, 'reason': 'Effort climbed every session'},
        {'kind': 'volume_change', 'muscle': 'neck', 'setsDelta': 2, 'reason': 'Neck looks small'},
      ],
    })}
```''';

/// What the sheet last put on the clipboard.
String? _copied;

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340); // 360 × 780 points
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  _copied = null;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') _copied = (call.arguments as Map)['text'] as String;
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(onPressed: () => coachShowWeeklyReviewSheet(context), child: const Text('open')),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String text) async {
  await tester.tap(find.text('2 · ${t.mealAiStepPaste}'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('weekly-review-answer')), text);
  await tester.pump();
  await tester.ensureVisible(find.byKey(const ValueKey('weekly-review-read')));
  await tester.tap(find.byKey(const ValueKey('weekly-review-read')));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    fit.coachClock = () => DateTime(2026, 11, 22, 9); // a Sunday
    setAppLanguage('en');
    fit.bodyweight.add(BodyweightEntry(DateTime(2026, 11, 16, 8), 80));
    fit.coachApplyAnswers(
        CoachAnswers(goal: CoachGoal.leanGain, status: CoachStatus.intermediate, days: const [1, 2, 4, 5]));
  });
  tearDown(() => fit.coachClock = DateTime.now);

  testWidgets('Copy prompt puts the week on the clipboard', (tester) async {
    await _open(tester);
    expect(find.text(t.weeklyReviewPrivacy), findsOneWidget);
    expect(find.text(coachReviewRangeLabel(DateTime(2026, 11, 16), DateTime(2026, 11, 22))), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('weekly-review-copy')));
    await tester.pump();
    expect(_copied, fit.coachReviewPrompt());
    expect(_copied, contains('2026-11-16 to 2026-11-22'));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(find.byKey(const ValueKey('weekly-review-answer')), findsOneWidget); // on to the reply step
    // Last 7 days.
    await tester.tap(find.text('1 · ${t.mealAiStepAsk}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.weeklyReviewLast7));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('weekly-review-copy')));
    await tester.pump();
    expect(_copied, fit.coachReviewPrompt(last7: true));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('a reply shows the review and what is not applied; Save stores it', (tester) async {
    await _open(tester);
    await _enter(tester, _reply());
    expect(find.text('Two sessions and steady bench progress.'), findsOneWidget);
    expect(find.text('Bench press up 2.5 kg'), findsOneWidget);
    expect(find.text('Deload next week'), findsOneWidget);
    expect(find.textContaining('Not applied: '), findsOneWidget);
    expect(tester.takeException(), isNull); // no overflow at 360 points
    await tester.ensureVisible(find.byKey(const ValueKey('weekly-review-save')));
    await tester.tap(find.byKey(const ValueKey('weekly-review-save')));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(fit.coachReviews, hasLength(1));
    expect(fit.coachReviews.single.proposalIds, hasLength(1));
    expect(fit.coachReviews.single.rejected, hasLength(1));
  });

  testWidgets('saving the same week again asks first; a past review opens read-only', (tester) async {
    fit.coachSaveReview(fit.coachReadReview(_reply()));
    await _open(tester);
    expect(find.text(t.weeklyReviewPast.toUpperCase()), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('weekly-review-past-2026-11-16')));
    await tester.tap(find.byKey(const ValueKey('weekly-review-past-2026-11-16')));
    await tester.pumpAndSettle();
    expect(find.text('Deload next week'), findsOneWidget);
    expect(find.text(t.weeklyReviewWaiting), findsOneWidget);
    expect(find.textContaining('Not applied: '), findsOneWidget);
    expect(find.byKey(const ValueKey('weekly-review-save')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(sentenceCase(t.back)));
    await tester.pumpAndSettle();
    await _enter(tester, _reply());
    await tester.ensureVisible(find.byKey(const ValueKey('weekly-review-save')));
    await tester.tap(find.byKey(const ValueKey('weekly-review-save')));
    await tester.pumpAndSettle();
    expect(find.text(t.weeklyReviewReplace), findsOneWidget);
    await tester.tap(find.text(t.weeklyReviewReplaceAction));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(fit.coachReviews, hasLength(1));
  });

  testWidgets('a broken reply offers the fix', (tester) async {
    await _open(tester);
    await _enter(tester, 'Sorry, here is the review: { "summary": "cut');
    expect(find.byKey(const ValueKey('weekly-review-error')), findsOneWidget);
    expect(find.text(t.weeklyReviewTruncated), findsOneWidget);
    expect(find.text(t.weeklyReviewCopyFix), findsOneWidget);
    expect(find.byKey(const ValueKey('weekly-review-save')), findsNothing);
    await _enter(tester, 'No JSON at all.');
    expect(find.text(t.weeklyReviewMalformed), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
