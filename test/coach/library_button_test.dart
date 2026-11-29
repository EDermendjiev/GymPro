// SPDX-License-Identifier: GPL-3.0-only
// The exercise library button on Progress, while Nutrition holds the library's tab.
import 'package:flutter/widgets.dart';
import 'package:gymmane/app/desktop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/coach/coach.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/screens/exercises_screen.dart';
import 'package:gymmane/screens/progress_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The library's way in on a phone: the row under Progress's title.
Finder get _button => find.descendant(
      of: find.byType(CoachLibraryRow),
      matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == t.exercises),
    );

/// The library's way in on a wide screen: the barbell button in Progress's header.
Finder get _wideButton => find.descendant(
      of: find.byType(CoachLibraryButton),
      matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == t.exercises),
    );

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340); // 360 × 780 points
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GymManeApp());
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _unpump(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    fit.coachClock = () => DateTime(2026, 11, 16, 9); // a Monday
    setAppLanguage('en');
  });
  tearDown(() => fit.coachClock = DateTime.now);

  testWidgets('Nutrition on: the button opens the library on top of Progress; back returns', (tester) async {
    fit.setNutritionBeta(true);
    // A logged workout, so the header's pill is its longest (History, Report, Share).
    final ex = fit.allExercises.first;
    fit.sessions.add(LoggedSession(DateTime(2026, 11, 13, 18), 3600, [
      LoggedExercise(ex.id, ex.name, ex.primary, [LoggedSet(8, 40)]),
    ]));
    fit.goProgress();
    await _pumpApp(tester);
    expect(find.byType(ProgressScreen), findsOneWidget);
    expect(tester.takeException(), isNull); // no overflow at 360 points
    expect(_button, findsOneWidget);
    expect(_wideButton, findsNothing); // the header row is upstream's, so the title keeps its room
    await tester.tap(_button);
    await _settle(tester);
    expect(find.byType(ExercisesScreen), findsOneWidget);
    expect(fit.route, 'exercises');
    expect(fit.routeDepth, 1);
    expect(fit.showNav, isFalse);
    expect(find.byType(CoachLibraryBack), findsOneWidget);
    expect(tester.takeException(), isNull);
    // System back.
    expect(fit.handleBack(), isTrue);
    expect(fit.route, 'progress');
    expect(fit.routeDepth, 0);
    // The arrow.
    fit.pushRoute('exercises');
    await _settle(tester);
    await tester.tap(find.byType(CoachLibraryBack));
    await _settle(tester);
    expect(fit.route, 'progress');
    await _unpump(tester);
  });

  testWidgets('wide: the barbell button sits in the header and opens the library', (tester) async {
    fit.setNutritionBeta(true);
    fit.goProgress();
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    DesktopScope.forceWide = true;
    addTearDown(() => DesktopScope.forceWide = false);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GymManeApp());
    await _settle(tester);
    expect(_wideButton, findsOneWidget);
    expect(_button, findsNothing);
    await tester.tap(_wideButton);
    await _settle(tester);
    expect(fit.route, 'exercises');
    expect(fit.routeDepth, 1);
    await _unpump(tester);
  });

  test('an exercise opened from the pushed library goes back to the library, then Progress', () {
    fit.setNutritionBeta(true);
    fit.goProgress();
    fit.pushRoute('exercises');
    fit.openExercise(fit.exercisesFiltered.first.id);
    expect(fit.route, 'exercise-detail');
    fit.handleBack();
    expect(fit.route, 'exercises');
    expect(fit.routeDepth, 1);
    fit.handleBack();
    expect(fit.route, 'progress');
  });

  testWidgets('Nutrition off: no button on Progress, and the library tab has no back arrow', (tester) async {
    fit.setNutritionBeta(false);
    fit.goProgress();
    await _pumpApp(tester);
    expect(find.byType(ProgressScreen), findsOneWidget);
    expect(_button, findsNothing);
    expect(_wideButton, findsNothing);
    fit.goExercises();
    await _settle(tester);
    expect(find.byType(ExercisesScreen), findsOneWidget);
    expect(find.byType(CoachLibraryBack), findsNothing);
    expect(fit.showNav, isTrue);
    expect(fit.handleBack(), isTrue);
    expect(fit.route, 'home');
    await _unpump(tester);
  });
}
