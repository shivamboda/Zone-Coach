import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

/// Read access to heart-rate recovery sessions.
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
}
