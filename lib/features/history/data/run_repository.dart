import 'package:drift/drift.dart';

import '../../../core/utils/activity.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';

/// Summary of a calendar week (Monday 00:00 → next Monday). Running
/// (outdoor and treadmill) and cardio machines (elliptical, bike) are kept
/// apart: a machine's km is its own estimate, not running distance.
class WeeklySummary {
  const WeeklySummary({
    required this.distanceM,
    required this.runCount,
    required this.movingTimeMs,
    this.runningTimeMs = 0,
    this.machineDistanceM = 0,
    this.dailyDistanceM = const [0, 0, 0, 0, 0, 0, 0],
    this.dailyMachineM = const [0, 0, 0, 0, 0, 0, 0],
  });

  /// Running distance per day, Monday first (7 entries).
  final List<double> dailyDistanceM;

  /// Machine distance per day, Monday first (7 entries).
  final List<double> dailyMachineM;

  /// Running distance (outdoor + treadmill).
  final double distanceM;

  /// Elliptical and bike distance (as typed in from the machine).
  final double machineDistanceM;

  /// All sessions, running and machines.
  final int runCount;

  /// Time of all sessions.
  final int movingTimeMs;

  /// Time of running sessions only (for pace).
  final int runningTimeMs;

  double? get avgPaceSecPerKm =>
      Fmt.paceFrom(metres: distanceM, movingMs: runningTimeMs);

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
    var machine = 0.0;
    var moving = 0;
    var running = 0;
    final daily = List<double>.filled(7, 0);
    final dailyMachine = List<double>.filled(7, 0);
    for (final r in runs) {
      moving += r.movingTimeMs;
      final day = weekStart == null
          ? -1
          : r.startedAt.difference(weekStart).inDays;
      final inWeek = day >= 0 && day < 7;
      if (r.isRunning) {
        distance += r.distanceM;
        running += r.movingTimeMs;
        if (inWeek) daily[day] += r.distanceM;
      } else {
        machine += r.distanceM;
        if (inWeek) dailyMachine[day] += r.distanceM;
      }
    }
    return WeeklySummary(
      distanceM: distance,
      machineDistanceM: machine,
      runCount: runs.length,
      movingTimeMs: moving,
      runningTimeMs: running,
      dailyDistanceM: daily,
      dailyMachineM: dailyMachine,
    );
  }
}
