import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/database/app_database.dart';
import 'package:zone_coach/core/design_system/machine_icon.dart';
import 'package:zone_coach/features/ghostlap/presentation/route_shape.dart';
import 'package:zone_coach/features/run_session/presentation/share/run_share_card.dart';

import '../../support/test_database.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  Future<Run> run({bool indoor = false, IndoorMachine? machine}) async {
    final id = await insertRun(
      db,
      startedAt: DateTime(2026, 12, 1, 19),
      distanceM: indoor ? 0 : 5000,
    );
    await (db.update(db.runs)..where((r) => r.id.equals(id))).write(
      RunsCompanion(
        indoor: Value(indoor),
        machine: Value(machine),
        avgHr: const Value(142),
        maxHr: const Value(165),
      ),
    );
    return (db.select(db.runs)..where((r) => r.id.equals(id))).getSingle();
  }

  Future<void> pump(WidgetTester tester, Widget card) => tester.pumpWidget(
    MaterialApp(
      home: Center(child: FittedBox(child: card)),
    ),
  );

  testWidgets('outdoor run: route, distance, pace and zones', (tester) async {
    final r = await run();
    await pump(
      tester,
      RunShareCard(
        run: r,
        theme: ShareTheme.midnight,
        path: const [(51.5, -0.1), (51.501, -0.101)],
        zoneTimes: const [
          Duration.zero,
          Duration(minutes: 1),
          Duration(minutes: 10),
          Duration(minutes: 12),
          Duration(minutes: 2),
          Duration.zero,
        ],
      ),
    );
    expect(find.byType(RouteShape), findsOneWidget);
    expect(find.text('5.00'), findsOneWidget);
    expect(find.text('PACE'), findsOneWidget);
    expect(find.text('TIME IN ZONES'), findsOneWidget);
    expect(find.text('48%'), findsOneWidget); // 12 of 25 minutes in zone 3
  });

  testWidgets('elliptical: machine icon, no pace, no zones without HR', (
    tester,
  ) async {
    final r = await run(indoor: true, machine: IndoorMachine.elliptical);
    await pump(tester, RunShareCard(run: r, theme: ShareTheme.volt));
    expect(find.byType(MachineIcon), findsOneWidget);
    expect(find.byType(RouteShape), findsNothing);
    expect(find.text('PACE'), findsNothing);
    expect(find.text('MAX HR'), findsOneWidget);
    expect(find.text('TIME IN ZONES'), findsNothing);
  });

  testWidgets('Clear renders a PNG with a transparent background', (
    tester,
  ) async {
    final r = await run();
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: RunShareCard(run: r, theme: ShareTheme.clear),
          ),
        ),
      ),
    );
    final alpha = await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = await image.toByteData(); // raw RGBA
      return bytes!.getUint8(4 * (5 * image.width + 5) + 3); // pixel (5,5)
    });
    expect(alpha, 0);
  });

  test('Clear is the only transparent theme', () {
    expect(
      ShareTheme.all.where((t) => t.background == null).map((t) => t.name),
      ['Clear'],
    );
  });
}
