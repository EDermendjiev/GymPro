// SPDX-License-Identifier: GPL-3.0-only
// The weekly review's ways in: the Progress card (phone and wide) and the Home card on the week's last day.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/desktop.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/coach/coach.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/screens/progress_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

final Finder _card = find.byKey(const ValueKey('coach-weekly-review-card'));

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpApp(WidgetTester tester, {bool wide = false}) async {
  if (wide) {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    DesktopScope.forceWide = true;
    addTearDown(() => DesktopScope.forceWide = false);
  } else {
    tester.view.physicalSize = const Size(1080, 2340); // 360 × 780 points
    tester.view.devicePixelRatio = 3;
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GymManeApp());
  await _settle(tester);
}

Future<void> _unpump(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

/// Saves now and lets the last timers run, so none is pending when the test ends.
Future<void> _finish(WidgetTester tester) async {
  fit.persistNow();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pumpSlot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.dark,
    home: const Scaffold(body: SingleChildScrollView(child: CoachHomeSlot())),
  ));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    fit.coachClock = () => DateTime(2026, 11, 22, 9); // a Sunday, the last day of a Monday week
    setAppLanguage('en');
  });
  tearDown(() => fit.coachClock = DateTime.now);

  group('Progress card', () {
    testWidgets('phone: shown while the module is on, opens the sheet; the latest review fills its line',
        (tester) async {
      fit.setCoachModule(CoachModule.progression, true);
      fit.goProgress();
      await _pumpApp(tester);
      expect(find.byType(ProgressScreen), findsOneWidget);
      expect(_card, findsOneWidget);
      expect(find.text(t.weeklyReviewPrompt), findsOneWidget);
      expect(tester.takeException(), isNull);
      fit.coachSaveReview(const CoachReviewReply(summary: 'Solid week.\nMore below.'));
      await _settle(tester);
      expect(
          find.text('${coachReviewRangeLabel(DateTime(2026, 11, 16), DateTime(2026, 11, 22))} · Solid week.'),
          findsOneWidget);
      await tester.ensureVisible(_card);
      await tester.tap(_card);
      await _settle(tester);
      expect(find.text(t.weeklyReviewPrivacy), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _unpump(tester);
    });

    testWidgets('off with every module off, and when switched off', (tester) async {
      fit.goProgress();
      await _pumpApp(tester);
      expect(find.byType(ProgressScreen), findsOneWidget);
      expect(_card, findsNothing);
      fit.setCoachModule(CoachModule.progression, true);
      fit.setCoachModule(CoachModule.review, false);
      await _settle(tester);
      expect(_card, findsNothing);
      await _unpump(tester);
    });

    testWidgets('wide: in the card list after the hero row', (tester) async {
      fit.setCoachModule(CoachModule.progression, true);
      fit.sessions.add(LoggedSession(DateTime(2026, 11, 18, 18), 3600, [
        LoggedExercise(fit.allExercises.first.id, fit.allExercises.first.name, fit.allExercises.first.primary,
            [LoggedSet(8, 40)]),
      ]));
      fit.goProgress();
      await _pumpApp(tester, wide: true);
      expect(_card, findsOneWidget);
      expect(tester.takeException(), isNull);
      await _unpump(tester);
    });
  });

  group('Home card', () {
    testWidgets('on the last day of the week; Not now puts it aside', (tester) async {
      fit.setCoachModule(CoachModule.progression, true);
      expect(fit.coachShowsHomeSlot, isTrue);
      await _pumpSlot(tester);
      expect(find.byType(CoachReviewDueCard), findsOneWidget);
      expect(find.text(t.weeklyReviewDue), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('coach-review-due-later')));
      await tester.pump();
      expect(find.text(t.weeklyReviewDue), findsNothing);
      expect(fit.coachReviewDue, isFalse);
      await _finish(tester);
    });

    testWidgets('Review opens the sheet; a saved review ends the card', (tester) async {
      fit.setCoachModule(CoachModule.progression, true);
      await _pumpSlot(tester);
      await tester.tap(find.byKey(const ValueKey('coach-review-due-open')));
      await tester.pumpAndSettle();
      expect(find.text(t.weeklyReviewPrivacy), findsOneWidget);
      Navigator.of(tester.element(find.text(t.weeklyReviewPrivacy))).pop();
      await tester.pumpAndSettle();
      fit.coachSaveReview(const CoachReviewReply(summary: 'Done.'));
      await tester.pump();
      expect(find.text(t.weeklyReviewDue), findsNothing);
      await _finish(tester);
    });

    testWidgets('not midweek, and not with the module off', (tester) async {
      fit.setCoachModule(CoachModule.progression, true);
      fit.coachClock = () => DateTime(2026, 11, 19, 9);
      await _pumpSlot(tester);
      expect(find.text(t.weeklyReviewDue), findsNothing);
      fit.coachClock = () => DateTime(2026, 11, 22, 9);
      fit.setCoachModule(CoachModule.review, false);
      await tester.pump();
      expect(find.text(t.weeklyReviewDue), findsNothing);
      await _finish(tester);
    });
  });
}
