import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

export 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Runs, GpsPoints, HrSamples, RecoverySessions, Routes, AppSettings],
)
class AppDatabase extends _$AppDatabase {
  /// Opens a database from any executor. Tests pass an in-memory one.
  AppDatabase(super.e);

  /// The on-device database used by the real app.
  AppDatabase.defaults() : super(driftDatabase(name: 'zone_coach'));

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      // v2: treadmill runs.
      if (from < 2) await m.addColumn(runs, runs.indoor);
      // v3: indoor machine (treadmill, elliptical, bike).
      if (from < 3) await m.addColumn(runs, runs.machine);
      // v4: the zone a recovery test started in.
      if (from < 4) {
        await m.addColumn(recoverySessions, recoverySessions.startZone);
      }
      // v5: whether the runner walked during a check after a run.
      if (from < 5) {
        await m.addColumn(recoverySessions, recoverySessions.walked);
      }
    },
    beforeOpen: (details) async {
      // SQLite ignores foreign keys unless explicitly enabled.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Permanently erases all personal data. Used by Settings → Delete all data.
  Future<void> deleteEverything() => transaction(() async {
    for (final table in allTables.toList().reversed) {
      await delete(table).go();
    }
  });
}
