// SPDX-License-Identifier: GPL-3.0-only
// The bar's fourth slot: Nutrition while the nutrition tracker is on, Exercises (upstream) while it is off.
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/coach.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      fit.coachGoNutritionTab();
      expect(fit.route, 'nutrition');
      expect(fit.routeDepth, 0);
    });

    test('Nutrition opened from elsewhere keeps the stack', () {
      fit.setNutritionBeta(true);
      fit.goHome();
      fit.goNutrition();
      expect(fit.route, 'nutrition');
      expect(fit.routeDepth, 1);
    });
  });
}
