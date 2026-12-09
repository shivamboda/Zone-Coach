import 'package:drift/drift.dart';

import '../../../core/utils/activity.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';

/// Summary of running in a calendar week (Monday 00:00 → next Monday).
class WeeklySummary {
  const WeeklySummary({
    required this.distanceM,
    required this.runCount,
    required this.movingTimeMs,
    this.dailyDistanceM = const [0, 0, 0, 0, 0, 0, 0],
  });

  /// Distance per day, Monday first (7 entries).
  final List<double> dailyDistanceM;

  final double distanceM;
  final int runCount;
  final int movingTimeMs;

  double? get avgPaceSecPerKm =>
      Fmt.paceFrom(metres: distanceM, movingMs: movingTimeMs);

  static const empty = WeeklySummary(
    distanceM: 0,
    runCount: 0,
    movingTimeMs: 0,
  );
}

/// Read/write access to recorded runs. UI code depends on this class, never
/// on Drift directly, so storage details can change without touching screens.
class RunRepository {
  RunRepository(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$RunsTable, Run> _completed() => _db.select(_db.runs)
    ..where(
      (r) => r.status.equalsValue(RunStatus.completed) & r.deletedAt.isNull(),
    );

  /// Completed runs, newest first.
  Stream<List<Run>> watchCompletedRuns({int? limit}) {
    final q = _completed()..orderBy([(r) => OrderingTerm.desc(r.startedAt)]);
    if (limit != null) q.limit(limit);
    return q.watch();
  }

  /// Totals for the week containing [now].
  Stream<WeeklySummary> watchWeeklySummary(DateTime now) {
    final start = startOfWeek(now);
    final end = start.add(const Duration(days: 7));
    final q = _completed()
      ..where(
        (r) =>
            r.startedAt.isBiggerOrEqualValue(start) &
            r.startedAt.isSmallerThanValue(end),
      );
    return q.watch().map((runs) => summarise(runs, weekStart: start));
  }

  /// Monday 00:00 local time of the week containing [d].
  static DateTime startOfWeek(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: d.weekday - DateTime.monday));
  }

  static WeeklySummary summarise(List<Run> runs, {DateTime? weekStart}) {
    var distance = 0.0;
    var moving = 0;
    final daily = List<double>.filled(7, 0);
    for (final r in runs) {
      moving += r.movingTimeMs;
      // Running distance only: an elliptical's or bike's "km" isn't.
      if (!r.isRunning) continue;
      distance += r.distanceM;
      if (weekStart != null) {
        final day = r.startedAt.difference(weekStart).inDays;
        if (day >= 0 && day < 7) daily[day] += r.distanceM;
      }
    }
    return WeeklySummary(
      distanceM: distance,
      runCount: runs.length,
      movingTimeMs: moving,
      dailyDistanceM: daily,
    );
  }
}
