import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/database/app_database.dart';
import 'package:zone_coach/core/design_system/machine_icon.dart';

void main() {
  test('every machine has its icon file', () {
    for (final m in IndoorMachine.values) {
      expect(File(MachineIcon.asset(m)).existsSync(), isTrue, reason: m.name);
    }
  });
}
