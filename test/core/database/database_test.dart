import 'package:drift/drift.dart' hide isNull;
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:stride_companion/core/database/app_database.dart';
import 'package:stride_companion/features/ghostlap/data/route_repository.dart';
import 'package:stride_companion/features/history/data/run_repository.dart';
import 'package:stride_companion/features/settings/data/settings_repository.dart';

import '../../support/test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  group('RunRepository', () {
    test('lists only completed, non-deleted runs, newest first', () async {
      final repo = RunRepository(db);
      await insertRun(db, startedAt: DateTime(2026, 11, 1));
      final newest = await insertRun(db, startedAt: DateTime(2026, 11, 5));
      await insertRun(
        db,
        startedAt: DateTime(2026, 11, 6),
        status: RunStatus.recording,
      );
      final deleted = await insertRun(db, startedAt: DateTime(2026, 11, 7));
      await (db.update(db.runs)..where((r) => r.id.equals(deleted))).write(
        RunsCompanion(deletedAt: Value(DateTime(2026, 11, 8))),
      );

      final runs = await repo.watchCompletedRuns().first;
      expect(runs.map((r) => r.id).first, newest);
      expect(runs, hasLength(2));
    });

    test(
      'weekly summary counts Monday–Sunday of the given week only',
      () async {
        final repo = RunRepository(db);
        // Week of Mon 23 Nov 2026 – Sun 29 Nov 2026.
        await insertRun(
          db,
          startedAt: DateTime(2026, 11, 22, 23, 59),
        ); // Sun before
        await insertRun(db, startedAt: DateTime(2026, 11, 23, 7));
        await insertRun(
          db,
          startedAt: DateTime(2026, 11, 29, 20),
          distanceM: 10000,
          movingTimeMs: 50 * 60 * 1000,
        );
        await insertRun(db, startedAt: DateTime(2026, 11, 30, 6)); // next Mon

        final s = await repo.watchWeeklySummary(DateTime(2026, 11, 26)).first;
        expect(s.runCount, 2);
        expect(s.distanceM, 15000);
        expect(s.avgPaceSecPerKm, 300);
      },
    );

    test('startOfWeek is Monday midnight', () {
      expect(
        RunRepository.startOfWeek(DateTime(2026, 11, 29, 18)),
        DateTime(2026, 11, 23),
      );
      expect(
        RunRepository.startOfWeek(DateTime(2026, 11, 23, 0, 0, 1)),
        DateTime(2026, 11, 23),
      );
    });
  });

  test('RouteRepository counts completed runs per route', () async {
    final route = await db
        .into(db.routes)
        .insertReturning(
          RoutesCompanion.insert(
            name: 'Park loop',
            distanceM: 5000,
            startLatitude: 0,
            startLongitude: 0,
          ),
        );
    await insertRun(db, startedAt: DateTime(2026, 11, 1), routeId: route.id);
    await insertRun(db, startedAt: DateTime(2026, 11, 2), routeId: route.id);

    final routes = await RouteRepository(db).watchRoutes().first;
    expect(routes.single.route.name, 'Park loop');
    expect(routes.single.runCount, 2);
  });

  test(
    'SettingsRepository persists theme mode, defaulting to system',
    () async {
      final repo = SettingsRepository(db);
      expect(await repo.watchThemeMode().first, ThemeMode.system);
      await repo.setThemeMode(ThemeMode.dark);
      expect(await repo.watchThemeMode().first, ThemeMode.dark);
    },
  );

  test('deleteEverything removes runs and their samples', () async {
    final runId = await insertRun(db, startedAt: DateTime(2026, 11, 1));
    await db
        .into(db.hrSamples)
        .insert(
          HrSamplesCompanion.insert(
            runId: runId,
            seq: 0,
            timestamp: DateTime(2026, 11, 1),
            bpm: 140,
            source: HrSourceKind.ble,
          ),
        );
    await db.deleteEverything();
    expect(await db.select(db.runs).get(), isEmpty);
    expect(await db.select(db.hrSamples).get(), isEmpty);
  });

  test('foreign keys are enforced', () async {
    await expectLater(
      db
          .into(db.hrSamples)
          .insert(
            HrSamplesCompanion.insert(
              runId: 'does-not-exist',
              seq: 0,
              timestamp: DateTime(2026),
              bpm: 100,
              source: HrSourceKind.simulated,
            ),
          ),
      throwsA(isA<Exception>()),
    );
  });
}
