import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/design_system/fun_components.dart';

void main() {
  testWidgets('tap a day to read its running and machine km', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WeekBars(
            values: [3000, 0, 0, 0, 0, 0, 0],
            machine: [0, 2000, 0, 0, 0, 0, 0],
            todayIndex: 2,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Wednesday  ·  No sessions'), findsOneWidget);

    await t.tap(find.bySemanticsLabel(RegExp('^Tuesday')));
    await t.pumpAndSettle();
    expect(find.text('Tuesday  ·  Machines 2.00 km'), findsOneWidget);

    await t.tap(find.bySemanticsLabel(RegExp('^Monday')));
    await t.pumpAndSettle();
    expect(find.text('Monday  ·  Running 3.00 km'), findsOneWidget);
  });
}
