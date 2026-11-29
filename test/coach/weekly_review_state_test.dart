// SPDX-License-Identifier: GPL-3.0-only
// The weekly review: its module switch.
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/model/coach_data.dart';

void main() {
  group('module', () {
    test('review defaults on when another module is on', () {
      final c = CoachData.fromJson({'v': 1, 'on': {'progression': true}});
      expect(c.isOn(CoachModule.review), isTrue);
    });

    test('review stays off when everything else is off', () {
      expect(CoachData.fromJson({'v': 1}).isOn(CoachModule.review), isFalse);
      expect(CoachData.empty().isOn(CoachModule.review), isFalse);
      expect(CoachData.empty().isEmpty, isTrue);
    });

    test('an explicit off is kept', () {
      final c = CoachData.fromJson({'v': 1, 'on': {'progression': true, 'review': false}});
      expect(c.isOn(CoachModule.review), isFalse);
      expect(CoachData.fromJson(c.toJson()).isOn(CoachModule.review), isFalse);
    });

    test('an explicit on is kept with every other module off', () {
      final c = CoachData.empty().withModule(CoachModule.review, true);
      expect(c.isOn(CoachModule.review), isTrue);
      expect(c.isEmpty, isFalse);
      expect(CoachData.fromJson(c.toJson()).isOn(CoachModule.review), isTrue);
    });

    test('nothing stored: it follows the other modules, also after a save and load', () {
      var c = CoachData.empty().withModule(CoachModule.progression, true);
      expect(c.isOn(CoachModule.review), isTrue);
      c = CoachData.fromJson(c.toJson());
      expect(c.toJson()['on'], isNot(contains('review')));
      c = c.withModule(CoachModule.progression, false);
      expect(c.isOn(CoachModule.review), isFalse);
    });

    test('switching another module leaves an explicit choice alone', () {
      var c = CoachData.empty().withModule(CoachModule.review, false).withModule(CoachModule.progression, true);
      expect(c.isOn(CoachModule.review), isFalse);
      c = c.withModule(CoachModule.review, true).withModule(CoachModule.progression, false);
      expect(c.isOn(CoachModule.review), isTrue);
    });
  });
}
