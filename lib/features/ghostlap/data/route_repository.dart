import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

/// A GhostLap route together with how many completed runs it contains.
class RouteWithCount {
  const RouteWithCount(this.route, this.runCount);
  final RunRoute route;
  final int runCount;
}

class RouteRepository {
  RouteRepository(this._db);

  final AppDatabase _db;

  Stream<List<RouteWithCount>> watchRoutes() {
    final count = _db.runs.id.count();
    final q =
        _db.select(_db.routes).join([
            leftOuterJoin(
              _db.runs,
              _db.runs.routeId.equalsExp(_db.routes.id) &
                  _db.runs.status.equalsValue(RunStatus.completed) &
                  _db.runs.deletedAt.isNull(),
            ),
          ])
          ..where(_db.routes.deletedAt.isNull())
          ..addColumns([count])
          ..groupBy([_db.routes.id])
          ..orderBy([OrderingTerm.desc(_db.routes.updatedAt)]);
    return q.watch().map(
      (rows) => [
        for (final row in rows)
          RouteWithCount(row.readTable(_db.routes), row.read(count) ?? 0),
      ],
    );
  }
}
