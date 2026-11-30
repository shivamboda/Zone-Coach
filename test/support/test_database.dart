import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:stride_companion/core/database/app_database.dart';

/// A fresh in-memory database for each test — fast and isolated.
AppDatabase newTestDatabase() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

/// Inserts a completed run and returns its id.
Future<String> insertRun(
  AppDatabase db, {
  required DateTime startedAt,
  double distanceM = 5000,
  int movingTimeMs = 25 * 60 * 1000,
  RunStatus status = RunStatus.completed,
  String? routeId,
}) async {
  final row = await db
      .into(db.runs)
      .insertReturning(
        RunsCompanion.insert(
          startedAt: startedAt,
          status: status,
          distanceM: Value(distanceM),
          movingTimeMs: Value(movingTimeMs),
          routeId: Value(routeId),
        ),
      );
  return row.id;
}
