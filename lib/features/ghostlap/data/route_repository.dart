import 'package:drift/drift.dart';
import 'package:logging/logging.dart';

import '../../../core/database/app_database.dart';
import '../../../sensors/location/location_fix.dart';
import '../../../core/utils/formatters.dart';
import '../domain/ghost.dart';
import '../domain/route_geometry.dart';

/// A GhostLap route together with summary stats.
class RouteWithCount {
  const RouteWithCount(this.route, this.runCount, {this.bestPaceSecPerKm});
  final RunRoute route;
  final int runCount;

  /// Fastest average pace on this route. Pace, not finish time, because
  /// runs on one route can differ in length (an extra section, a skipped
  /// corner).
  final double? bestPaceSecPerKm;
}

/// Which previous run to race.
enum GhostChoice { best, last }

class RouteRepository {
  RouteRepository(this._db);

  final AppDatabase _db;
  final _log = Logger('Routes');
  static const _rules = RouteMatchRules();

  /// Average moving pace in seconds per km (ms per metre is the same
  /// number).
  static Expression<double> _pace($RunsTable r) =>
      r.movingTimeMs.cast<double>() / r.distanceM;

  static const _backfillKey = 'routes_matched_v2';

  /// One-off: match runs saved before the route rules were relaxed, so
  /// earlier loops of different lengths get linked. Oldest first, so
  /// later runs join the routes earlier ones create.
  Future<void> backfillRoutes() async {
    final done = await (_db.select(
      _db.appSettings,
    )..where((s) => s.key.equals(_backfillKey))).getSingleOrNull();
    if (done != null) return;
    final runs =
        await (_db.select(_db.runs)
              ..where(
                (r) =>
                    r.routeId.isNull() &
                    r.status.equalsValue(RunStatus.completed) &
                    r.deletedAt.isNull(),
              )
              ..orderBy([(r) => OrderingTerm.asc(r.startedAt)]))
            .get();
    for (final r in runs) {
      // An earlier iteration may already have put this run on a route.
      final fresh = await getRun(r.id);
      if (fresh?.routeId == null) await assignRoute(r.id);
    }
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: _backfillKey, value: 'done'),
        );
  }

  Stream<List<RouteWithCount>> watchRoutes() {
    final count = _db.runs.id.count();
    final best = _pace(_db.runs).min();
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
          ..addColumns([count, best])
          ..groupBy([_db.routes.id])
          ..orderBy([OrderingTerm.desc(_db.routes.updatedAt)]);
    return q.watch().map(
      (rows) => [
        for (final row in rows)
          RouteWithCount(
            row.readTable(_db.routes),
            row.read(count) ?? 0,
            bestPaceSecPerKm: row.read(best),
          ),
      ],
    );
  }

  Future<RunRoute?> getRoute(String id) =>
      (_db.select(_db.routes)..where((r) => r.id.equals(id))).getSingleOrNull();

  /// Completed runs on a route, fastest average pace first.
  Stream<List<Run>> watchAttempts(String routeId) =>
      (_db.select(_db.runs)
            ..where(
              (r) =>
                  r.routeId.equals(routeId) &
                  r.status.equalsValue(RunStatus.completed) &
                  r.deletedAt.isNull(),
            )
            ..orderBy([(r) => OrderingTerm.asc(_pace(r))]))
          .watch();

  Future<void> rename(String routeId, String name) =>
      (_db.update(_db.routes)..where((r) => r.id.equals(routeId))).write(
        RoutesCompanion(name: Value(name), updatedAt: Value(DateTime.now())),
      );

  /// Accepted GPS positions of a run, thinned to every [every]th point
  /// (plenty for shape matching, much faster).
  Future<List<LatLon>> runPath(String runId, {int every = 3}) async {
    final rows =
        await (_db.select(_db.gpsPoints)
              ..where((p) => p.runId.equals(runId) & p.accepted.equals(true))
              ..orderBy([(p) => OrderingTerm.asc(p.seq)]))
            .get();
    return [
      for (var i = 0; i < rows.length; i++)
        if (i % every == 0 || i == rows.length - 1)
          (rows[i].latitude, rows[i].longitude),
    ];
  }

  /// After a run is saved: find which route it belongs to (or create one
  /// when it matches an earlier run that had none). Returns the route id.
  Future<String?> assignRoute(String runId) async {
    final run = await (_db.select(
      _db.runs,
    )..where((r) => r.id.equals(runId))).getSingleOrNull();
    if (run == null || run.distanceM < 300) return null;
    final path = await runPath(runId);
    if (path.length < 2) return null;

    final others =
        await (_db.select(_db.runs)
              ..where(
                (r) =>
                    r.id.isNotValue(runId) &
                    r.status.equalsValue(RunStatus.completed) &
                    r.deletedAt.isNull() &
                    r.distanceM.isBetweenValues(
                      run.distanceM * (1 - _rules.maxLengthDiff),
                      run.distanceM / (1 - _rules.maxLengthDiff),
                    ),
              )
              ..orderBy([(r) => OrderingTerm.desc(r.startedAt)]))
            .get();
    // Prefer runs already on a route, so new runs join existing routes.
    others.sort(
      (a, b) => (a.routeId == null ? 1 : 0) - (b.routeId == null ? 1 : 0),
    );

    for (final other in others) {
      final otherPath = await runPath(other.id);
      if (otherPath.isEmpty) continue;
      final startGap = haversineM(
        path.first.$1,
        path.first.$2,
        otherPath.first.$1,
        otherPath.first.$2,
      );
      if (startGap > _rules.maxStartGapM) continue;
      if (!sameRoute(
        path,
        otherPath,
        lengthA: run.distanceM,
        lengthB: other.distanceM,
      )) {
        continue;
      }
      var routeId = other.routeId;
      if (routeId == null) {
        final count = await _db.routes.count().getSingle();
        final route = await _db
            .into(_db.routes)
            .insertReturning(
              RoutesCompanion.insert(
                name: 'Route ${count + 1} · ${Fmt.km(run.distanceM)} km',
                distanceM: run.distanceM,
                startLatitude: path.first.$1,
                startLongitude: path.first.$2,
              ),
            );
        routeId = route.id;
        await _setRoute(other.id, routeId);
      }
      await _setRoute(runId, routeId);
      await (_db.update(_db.routes)..where((r) => r.id.equals(routeId!))).write(
        RoutesCompanion(updatedAt: Value(DateTime.now())),
      );
      _log.info('Run $runId matched route $routeId');
      return routeId;
    }
    return null;
  }

  Future<void> _setRoute(String runId, String routeId) =>
      (_db.update(_db.runs)..where((r) => r.id.equals(runId))).write(
        RunsCompanion(
          routeId: Value(routeId),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Live auto-detection: the known routes this run could be on so far,
  /// most recently run first. Routes that share a start all fit until they
  /// part ways, so the caller looks again further on.
  Future<List<String>> matchingRoutes(
    List<LatLon> currentPath, {
    Set<String> except = const {},
  }) async {
    if (currentPath.length < 2) return const [];
    final routes =
        await (_db.select(_db.routes)
              ..where((r) => r.deletedAt.isNull())
              ..orderBy([(r) => OrderingTerm.desc(r.updatedAt)]))
            .get();
    final fits = <String>[];
    for (final route in routes) {
      if (except.contains(route.id)) continue;
      final gap = haversineM(
        currentPath.first.$1,
        currentPath.first.$2,
        route.startLatitude,
        route.startLongitude,
      );
      if (gap > _rules.maxStartGapM) continue;
      final attempt =
          await (_db.select(_db.runs)
                ..where((r) => r.routeId.equals(route.id))
                ..orderBy([(r) => OrderingTerm.desc(r.startedAt)])
                ..limit(1))
              .getSingleOrNull();
      if (attempt == null) continue;
      if (followsRouteStart(currentPath, await runPath(attempt.id))) {
        fits.add(route.id);
      }
    }
    return fits;
  }

  /// Shape of a route (from its most recent run), for drawing.
  Future<List<LatLon>> routeShape(String routeId) async {
    final run = await ghostRun(routeId, GhostChoice.last);
    return run == null ? const [] : runPath(run.id, every: 5);
  }

  /// The run to race on [routeId].
  Future<Run?> ghostRun(String routeId, GhostChoice choice) =>
      (_db.select(_db.runs)
            ..where(
              (r) =>
                  r.routeId.equals(routeId) &
                  r.status.equalsValue(RunStatus.completed) &
                  r.deletedAt.isNull(),
            )
            ..orderBy([
              choice == GhostChoice.best
                  ? (r) => OrderingTerm.asc(_pace(r))
                  : (r) => OrderingTerm.desc(r.startedAt),
            ])
            ..limit(1))
          .getSingleOrNull();

  Future<Run?> getRun(String runId) => (_db.select(
    _db.runs,
  )..where((r) => r.id.equals(runId))).getSingleOrNull();

  /// Loads a run as a ghost (distance/time profile + heart rate).
  Future<Ghost?> loadGhost(String runId) async {
    final run = await getRun(runId);
    if (run == null) return null;
    final pts =
        await (_db.select(_db.gpsPoints)
              ..where((p) => p.runId.equals(runId) & p.accepted.equals(true))
              ..orderBy([(p) => OrderingTerm.asc(p.seq)]))
            .get();
    final hr =
        await (_db.select(_db.hrSamples)
              ..where((h) => h.runId.equals(runId))
              ..orderBy([(h) => OrderingTerm.asc(h.seq)]))
            .get();
    if (pts.length < 2) return null;
    return Ghost(
      runId: runId,
      startedAt: run.startedAt,
      distanceTime: [
        for (final p in pts)
          (p.distanceM, p.timestamp.difference(run.startedAt)),
      ],
      hrByTime: [
        for (final h in hr) (h.timestamp.difference(run.startedAt), h.bpm),
      ],
    );
  }
}
