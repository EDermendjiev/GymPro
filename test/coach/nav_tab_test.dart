// SPDX-License-Identifier: GPL-3.0-only
// The bar's fourth slot: Nutrition while the nutrition tracker is on, Exercises (upstream) while it is off.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/desktop.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/coach/coach.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/screens/exercises_screen.dart';
import 'package:gymmane/screens/home_screen.dart';
import 'package:gymmane/screens/nutrition_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/widgets/home_folder.dart';
import 'package:gymmane/widgets/svg_icon.dart';
import 'package:gymmane/widgets/ui_kit.dart' show RoundBtn, ScreenHeader, sentenceCase, titleCase;
import 'package:shared_preferences/shared_preferences.dart';

/// A bar item: the bottom bar gives each tab a button with its label as the semantic label.
Finder _barItem(String label) =>
    find.byWidgetPredicate((w) => w is Semantics && w.properties.button == true && w.properties.label == label);

Future<void> _pumpApp(WidgetTester tester, {bool wide = false}) async {
  if (wide) {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    DesktopScope.forceWide = true;
    addTearDown(() => DesktopScope.forceWide = false);
  } else {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const GymManeApp());
  await _settle(tester);
}

/// Lets a route change finish. Some screens animate forever, so pumpAndSettle is not used.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _unpump(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

/// The back arrow of a screen header.
final Finder _backArrow = find.descendant(
  of: find.byType(ScreenHeader),
  matching: find.byWidgetPredicate((w) => w is RoundBtn && identical(w.icon, Ic.chevronLeft)),
);

/// Home's Nutrition card.
final Finder _nutritionFolder = find.byWidgetPredicate((w) => w is HomeFolder && w.onTap == fit.goNutrition);

/// The sidebar's entry named [label].
Finder _side(String label) => find.descendant(
      of: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Sidebar'),
      matching: find.byWidgetPredicate((w) => w is Text && w.data == label),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    fit.coachClock = () => DateTime(2026, 11, 16, 9); // a Monday
  });
  tearDown(() => fit.coachClock = DateTime.now);

  group('slot chooser', () {
    test('Nutrition on → slot 2 is Nutrition; off → Exercises', () {
      fit.setNutritionBeta(true);
      expect(coachSlotTab().route, 'nutrition');
      fit.setNutritionBeta(false);
      expect(coachSlotTab().route, 'exercises');
    });

    test('the Nutrition tab empties the route stack', () {
      fit.setNutritionBeta(true);
      fit.goProgress();
      fit.goPreferences();
      expect(fit.routeDepth, 1);
      fit.goNutrition();
      expect(fit.route, 'nutrition');
      expect(fit.routeDepth, 0);
      expect(fit.showNav, isTrue);
    });

    test('every way in opens Nutrition as the tab: the supplements link, the widget, a share', () {
      fit.setNutritionBeta(true);
      fit.goProgress();
      fit.goPreferences();
      fit.openSupplements(const ['x']);
      expect(fit.route, 'nutrition');
      expect(fit.routeDepth, 0);
      expect(fit.showNav, isTrue);
      fit.goHome();
      fit.goNutrition();
      expect(fit.routeDepth, 0);
      expect(fit.handleBack(), isTrue);
      expect(fit.route, 'home');
    });

    test('Nutrition off: nothing opens it', () {
      fit.setNutritionBeta(false);
      fit.goNutrition();
      expect(fit.route, 'home');
    });
  });

  group('bar and sidebar', () {
    setUp(() => setAppLanguage('en'));

    testWidgets("Nutrition on: the bar holds Nutrition in Exercises' place; tapping it opens it as a tab",
        (tester) async {
      fit.setNutritionBeta(true);
      await _pumpApp(tester);
      expect(_barItem(t.nutrition), findsOneWidget);
      expect(_barItem(t.exercises), findsNothing);
      await tester.tap(_barItem(t.nutrition));
      await _settle(tester);
      expect(find.byType(NutritionScreen), findsOneWidget);
      expect(fit.route, 'nutrition');
      expect(fit.routeDepth, 0);
      expect(_barItem(t.nutrition), findsOneWidget);
      await _unpump(tester);
    });

    testWidgets("Nutrition off: the bar is upstream's, with Exercises", (tester) async {
      fit.setNutritionBeta(false);
      await _pumpApp(tester);
      expect(_barItem(t.exercises), findsOneWidget);
      expect(_barItem(t.nutrition), findsNothing);
      await tester.tap(_barItem(t.exercises));
      await _settle(tester);
      expect(find.byType(ExercisesScreen), findsOneWidget);
      await _unpump(tester);
    });

    testWidgets('wide: Nutrition in the main list, Exercises in the small list', (tester) async {
      fit.setNutritionBeta(true);
      await _pumpApp(tester, wide: true);
      final nutrition = _side(sentenceCase(t.nutrition));
      final exercises = _side(titleCase(t.exercises));
      final routines = _side(titleCase(t.routines));
      expect(nutrition, findsOneWidget);
      expect(exercises, findsOneWidget);
      expect(tester.getTopLeft(nutrition).dy, lessThan(tester.getTopLeft(routines).dy));
      expect(tester.getTopLeft(exercises).dy, greaterThan(tester.getTopLeft(routines).dy));
      await tester.tap(nutrition);
      await _settle(tester);
      expect(fit.route, 'nutrition');
      expect(fit.routeDepth, 0);
      await _unpump(tester);
    });

    testWidgets('wide, Nutrition off: Exercises in the main list, no Nutrition', (tester) async {
      fit.setNutritionBeta(false);
      await _pumpApp(tester, wide: true);
      final exercises = _side(titleCase(t.exercises));
      expect(exercises, findsOneWidget);
      expect(tester.getTopLeft(exercises).dy, lessThan(tester.getTopLeft(_side(titleCase(t.routines))).dy));
      expect(_side(sentenceCase(t.nutrition)), findsNothing);
      await _unpump(tester);
    });
  });

  group('Nutrition header and switch', () {
    setUp(() => setAppLanguage('en'));

    testWidgets('opened as the tab: no back arrow; back goes Home', (tester) async {
      fit.setNutritionBeta(true);
      await _pumpApp(tester);
      fit.goNutrition();
      await _settle(tester);
      expect(find.byType(NutritionScreen), findsOneWidget);
      expect(_backArrow, findsNothing);
      expect(fit.handleBack(), isTrue);
      expect(fit.route, 'home');
      await _unpump(tester);
    });

    testWidgets('Home has no Nutrition card while Nutrition is a tab', (tester) async {
      fit.setNutritionBeta(true);
      fit.setHomeOrder(['folders', 'nutrition', 'weekdays', 'steps', 'week', 'routines', 'activity', 'recommended', 'recovery']);
      await _pumpApp(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(HomeFolder), findsWidgets); // the other folders are there
      expect(_nutritionFolder, findsNothing);
      await _unpump(tester);
    });

    test('Home never lists the Nutrition card, with Nutrition on or off', () {
      for (final on in [true, false]) {
        fit.setNutritionBeta(on);
        expect(fit.homeOrderShown, isNot(contains('nutrition')));
        expect(fit.homeOrderShown, contains('folders'));
      }
    });

    test('switched off while open → Home', () {
      fit.setNutritionBeta(true);
      fit.goNutrition();
      fit.setNutritionBeta(false);
      expect(fit.route, 'home');
      fit.setNutritionBeta(true);
      fit.goProgress();
      fit.setNutritionBeta(false);
      expect(fit.route, 'progress');
    });
  });
}
