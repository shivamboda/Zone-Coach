import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/design_system/app_theme.dart';
import 'package:zone_coach/features/zone_coach/domain/hr_zones.dart';
import 'package:zone_coach/features/zone_coach/domain/zone_coach.dart';
import 'package:zone_coach/features/zone_coach/presentation/zone_bar.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    int? current,
    int? bpm,
    ZoneStatus status = ZoneStatus.unknown,
  }) async {
    // A narrow phone: 360 dp wide.
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: ZoneBar(
              currentZone: current,
              targetZone: 3,
              status: status,
              zones: const HrZones(191),
              bpm: bpm,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester) =>
      tester.widget<RichText>(find.byType(RichText).first).text.toPlainText();

  testWidgets('shows current zone and target range without overflow', (
    tester,
  ) async {
    await pump(tester, current: 2, bpm: 125, status: ZoneStatus.below);
    expect(text(tester), 'Zone 2  ·  target 134–152');
    expect(tester.takeException(), isNull);
  });

  testWidgets('below zone 1 says so', (tester) async {
    await pump(tester, current: 0, bpm: 80);
    expect(text(tester), startsWith('Below zone 1'));
  });

  testWidgets('no reading: no marker', (tester) async {
    await pump(tester, current: null);
    expect(find.byType(AnimatedPositioned), findsNothing);
  });
}
