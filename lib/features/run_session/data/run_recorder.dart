import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../sensors/audio/cue_log.dart';
import '../domain/run_analysis.dart';

/// Running totals written to the run row on every save, so a run that is
/// interrupted (crash, battery dies, app killed) can be recovered with
/// correct numbers up to the last save.
class RunAggregate {
  const RunAggregate({
    required this.distanceM,
    required this.movingTime,
    required this.elapsed,
    this.avgHr,
    this.maxHr,
    this.hrSource,
  });

  final double distanceM;
  final Duration movingTime;
  final Duration elapsed;
  final int? avgHr;
  final int? maxHr;
  final HrSourceKind? hrSource;

  RunsCompanion toCompanion() => RunsCompanion(
    distanceM: Value(distanceM),
    movingTimeMs: Value(movingTime.inMilliseconds),
    elapsedTimeMs: Value(elapsed.inMilliseconds),
    avgHr: Value(avgHr),
    maxHr: Value(maxHr),
    hrSource: Value(hrSource),
    updatedAt: Value(DateTime.now()),
  );
}

class RunDetails {
  const RunDetails({
    required this.run,
    required this.splits,
    required this.hrQuality,
    required this.gpsPointCount,
    required this.gpsRejectedCount,
    this.hrSamples = const [],
  });

  /// (time, bpm) of every heart-rate reading, for time-in-zone.
  final List<(DateTime, int)> hrSamples;

  final Run run;
  final List<StoredSplit> splits;
  final HrQuality hrQuality;
  final int gpsPointCount;
  final int gpsRejectedCount;
}

/// Writes a run to the database incrementally while it is being recorded.
class RunRecorder {
  RunRecorder(this._db, {this.deleteCueLogs = false});

  final AppDatabase _db;

  /// Also delete a run's cue log with it (off in tests: needs real storage).
  final bool deleteCueLogs;

  Future<String> createRun(
    DateTime startedAt, {
    bool indoor = false,
    IndoorMachine? machine,
  }) async {
    final row = await _db
        .into(_db.runs)
        .insertReturning(
          RunsCompanion.insert(
            startedAt: startedAt,
            status: RunStatus.recording,
            indoor: Value(indoor),
            machine: Value(indoor ? machine : null),
          ),
        );
    return row.id;
  }

  /// Appends buffered samples and updates totals in one transaction, so the
  /// database never holds samples without matching totals or vice versa.
  Future<void> save({
    required String runId,
    required List<GpsPointsCompanion> gps,
    required List<HrSamplesCompanion> hr,
    required RunAggregate aggregate,
  }) => _db.transaction(() async {
    await _db.batch((b) {
      b.insertAll(_db.gpsPoints, gps);
      b.insertAll(_db.hrSamples, hr);
    });
    await (_db.update(
      _db.runs,
    )..where((r) => r.id.equals(runId))).write(aggregate.toCompanion());
  });

  /// Heart-rate readings taken after the run's totals were final.
  Future<void> appendHr(List<HrSamplesCompanion> hr) =>
      _db.batch((b) => b.insertAll(_db.hrSamples, hr));

  Future<void> complete(String runId, DateTime endedAt) =>
      (_db.update(_db.runs)..where((r) => r.id.equals(runId))).write(
        RunsCompanion(
          status: const Value(RunStatus.completed),
          endedAt: Value(endedAt),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Corrects which machine an indoor session was on (picked wrong before
  /// starting).
  Future<void> setMachine(String runId, IndoorMachine machine) =>
      (_db.update(_db.runs)..where((r) => r.id.equals(runId))).write(
        RunsCompanion(
          machine: Value(machine),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Sets an indoor session's distance (typed in from the machine display).
  Future<void> setDistance(String runId, double metres) =>
      (_db.update(_db.runs)..where((r) => r.id.equals(runId))).write(
        RunsCompanion(
          distanceM: Value(metres),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Stores a finished recovery test.
  Future<void> saveRecovery({
    required String? runId,
    required DateTime startedAt,
    required RecoveryMode mode,
    required RecoveryStatus status,
    required int startHr,
    int? startZone,
    bool? walked,
    required int? hr60,
    required int? hr120,
    required HrSourceKind source,
  }) => _db
      .into(_db.recoverySessions)
      .insert(
        RecoverySessionsCompanion.insert(
          runId: Value(runId),
          startedAt: startedAt,
          mode: mode,
          status: status,
          startHr: startHr,
          startZone: Value(startZone),
          walked: Value(walked),
          hr60: Value(hr60),
          hr120: Value(hr120),
          hrSource: source,
        ),
      );

  /// Permanently deletes a run, its samples (cascade) and its cue log.
  Future<void> delete(String runId) async {
    await (_db.delete(_db.runs)..where((r) => r.id.equals(runId))).go();
    if (deleteCueLogs) await CueLog.delete(runId);
  }

  /// A run left in "recording" state by a crash or a killed app.
  Future<Run?> findUnfinished({String? excludingId}) async {
    final q = _db.select(_db.runs)
      ..where((r) => r.status.equalsValue(RunStatus.recording))
      ..orderBy([(r) => OrderingTerm.desc(r.startedAt)])
      ..limit(1);
    final run = await q.getSingleOrNull();
    return run?.id == excludingId ? null : run;
  }

  /// Saves an interrupted run using the totals from its last save. The end
  /// time is the last sample we actually have — never invented.
  Future<void> recoverUnfinished(Run run) async {
    final lastGps = _db.gpsPoints.timestamp.max();
    final lastHr = _db.hrSamples.timestamp.max();
    final g =
        await (_db.selectOnly(_db.gpsPoints)
              ..addColumns([lastGps])
              ..where(_db.gpsPoints.runId.equals(run.id)))
            .getSingle();
    final h =
        await (_db.selectOnly(_db.hrSamples)
              ..addColumns([lastHr])
              ..where(_db.hrSamples.runId.equals(run.id)))
            .getSingle();
    final candidates = [
      g.read(lastGps),
      h.read(lastHr),
      run.startedAt.add(Duration(milliseconds: run.elapsedTimeMs)),
    ].whereType<DateTime>().toList()..sort();
    await complete(run.id, candidates.last);
  }

  Future<RunDetails?> loadDetails(String runId) async {
    final run = await (_db.select(
      _db.runs,
    )..where((r) => r.id.equals(runId))).getSingleOrNull();
    if (run == null) return null;
    final points =
        await (_db.select(_db.gpsPoints)
              ..where((p) => p.runId.equals(runId))
              ..orderBy([(p) => OrderingTerm.asc(p.seq)]))
            .get();
    final hr =
        await (_db.select(_db.hrSamples)
              ..where((h) => h.runId.equals(runId))
              ..orderBy([(h) => OrderingTerm.asc(h.seq)]))
            .get();
    final accepted = points.where((p) => p.accepted).toList();
    // Readings taken after Finish (the recovery check) aren't part of it.
    final end = run.endedAt;
    if (end != null) hr.removeWhere((h) => h.timestamp.isAfter(end));
    return RunDetails(
      run: run,
      splits: computeSplits([
        for (final p in accepted) (p.timestamp, p.distanceM),
      ]),
      hrQuality: computeHrQuality([for (final h in hr) h.timestamp]),
      hrSamples: [for (final h in hr) (h.timestamp, h.bpm)],
      gpsPointCount: points.length,
      gpsRejectedCount: points.length - accepted.length,
    );
  }
}
