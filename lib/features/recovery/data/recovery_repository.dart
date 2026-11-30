import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

/// Heart-rate readings around one recovery test, as seconds since the test
/// started (negative = the effort just before).
typedef RecoveryCurve = List<(double, int)>;

class RecoveryRepository {
  RecoveryRepository(this._db);

  final AppDatabase _db;

  /// All non-deleted sessions, newest first.
  Stream<List<RecoverySession>> watchSessions() {
    final q = _db.select(_db.recoverySessions)
      ..where((s) => s.deletedAt.isNull())
      ..orderBy([(s) => OrderingTerm.desc(s.startedAt)]);
    return q.watch();
  }

  Future<RecoverySession?> getSession(String id) => (_db.select(
    _db.recoverySessions,
  )..where((s) => s.id.equals(id))).getSingleOrNull();

  /// The heart-rate curve from 10 s before to 125 s after the test started,
  /// taken from the run's recorded samples.
  Future<RecoveryCurve> loadCurve(RecoverySession s) async {
    final runId = s.runId;
    if (runId == null) return const [];
    final from = s.startedAt.subtract(const Duration(seconds: 10));
    final to = s.startedAt.add(const Duration(seconds: 125));
    final rows =
        await (_db.select(_db.hrSamples)
              ..where(
                (h) =>
                    h.runId.equals(runId) &
                    h.timestamp.isBetweenValues(from, to),
              )
              ..orderBy([(h) => OrderingTerm.asc(h.timestamp)]))
            .get();
    return [
      for (final r in rows)
        (r.timestamp.difference(s.startedAt).inMilliseconds / 1000, r.bpm),
    ];
  }

  Future<void> delete(String id) =>
      (_db.delete(_db.recoverySessions)..where((s) => s.id.equals(id))).go();
}
