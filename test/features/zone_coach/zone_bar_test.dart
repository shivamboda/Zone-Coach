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
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows bpm ranges and the target tag without overflow', (
    tester,
  ) async {
    await pump(tester, current: 2, status: ZoneStatus.below);
    expect(find.text('134–152'), findsOneWidget); // zone 3 range, max 191
    expect(find.text('TARGET'), findsOneWidget);
    expect(find.text('BELOW TARGET'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('below zone 1 says so', (tester) async {
    await pump(tester, current: 0);
    expect(find.text('BELOW ZONE 1 — WARMING UP'), findsOneWidget);
  });

  testWidgets('current = target: in-zone badge, no TARGET tag', (tester) async {
    await pump(tester, current: 3, status: ZoneStatus.inZone);
    expect(find.text('IN TARGET ZONE'), findsOneWidget);
    expect(find.text('TARGET'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
