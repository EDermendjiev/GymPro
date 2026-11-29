// SPDX-License-Identifier: GPL-3.0-only
// The app's name comes from one constant, and no screen writes the upstream name where the fork's belongs.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/coach/coach.dart';

void main() {
  test('the app has one name', () => expect(coachAppName, 'GymPro'));

  test('the title and the wide sidebar use the constant', () {
    expect(File('lib/app/gymmane_app.dart').readAsStringSync(), contains('const _kAppName = coachAppName;'));
    final shell = File('lib/app/app_shell.dart').readAsStringSync();
    expect(shell, isNot(contains("Text('GymMane'")));
    expect(shell, contains('Text(coachAppName'));
  });
}
