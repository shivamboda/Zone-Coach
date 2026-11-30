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
  AppDatabase.defaults() : super(driftDatabase(name: 'stride_companion'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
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
