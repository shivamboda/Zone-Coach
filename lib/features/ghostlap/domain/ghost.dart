/// A previous run, replayed by **distance**: "when the ghost had covered
/// 1,500 m, how long had it taken, and what was its heart rate?".
///
/// Comparing at equal distance (not equal time, not raw coordinates) is what
/// makes GhostLap robust: both runs' distances come from the same GPS
/// filter, so small GPS deviations affect both similarly and largely cancel.
class Ghost {
  Ghost({
    required this.runId,
    required this.startedAt,
    required List<(double, Duration)> distanceTime,
    List<(Duration, int)> hrByTime = const [],
  }) : _dt = _monotonic(distanceTime),
       _hr = hrByTime;

  final String runId;
  final DateTime startedAt;

  /// (distance m, time since start) — strictly increasing distance.
  final List<(double, Duration)> _dt;

  /// (time since start, bpm).
  final List<(Duration, int)> _hr;

  static List<(double, Duration)> _monotonic(List<(double, Duration)> raw) {
    final out = <(double, Duration)>[];
    for (final p in raw) {
      if (out.isEmpty || p.$1 > out.last.$1) out.add(p);
    }
    return out;
  }

  double get totalDistanceM => _dt.isEmpty ? 0 : _dt.last.$1;
  Duration get totalTime => _dt.isEmpty ? Duration.zero : _dt.last.$2;

  /// Time the ghost reached [distanceM], interpolated; null beyond its end.
  Duration? timeAt(double distanceM) {
    if (_dt.isEmpty || distanceM > totalDistanceM) return null;
    if (distanceM <= _dt.first.$1) return _dt.first.$2;
    var lo = 0, hi = _dt.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      if (_dt[mid].$1 < distanceM) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final (d0, t0) = _dt[lo];
    final (d1, t1) = _dt[hi];
    final f = (distanceM - d0) / (d1 - d0);
    return t0 + (t1 - t0) * f;
  }

  /// Distance the ghost had covered at [time], interpolated.
  double distanceAt(Duration time) {
    if (_dt.isEmpty) return 0;
    if (time <= _dt.first.$2) return _dt.first.$1;
    if (time >= _dt.last.$2) return _dt.last.$1;
    var lo = 0, hi = _dt.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      if (_dt[mid].$2 < time) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final (d0, t0) = _dt[lo];
    final (d1, t1) = _dt[hi];
    final span = (t1 - t0).inMilliseconds;
    final f = span == 0 ? 0 : (time - t0).inMilliseconds / span;
    return d0 + (d1 - d0) * f;
  }

  /// Ghost's average heart rate between two distances, or null if no data.
  int? avgHrBetween(double fromM, double toM) {
    final a = timeAt(fromM);
    final b = timeAt(toM);
    if (a == null || b == null || _hr.isEmpty) return null;
    final inRange = _hr.where((h) => h.$1 >= a && h.$1 <= b).toList();
    if (inRange.isEmpty) return null;
    return (inRange.map((h) => h.$2).reduce((x, y) => x + y) / inRange.length)
        .round();
  }
}

/// One comparison against the ghost.
class GhostComparison {
  const GhostComparison({
    required this.atDistanceM,
    required this.gapSeconds,
    required this.gapMetres,
    this.hrDiff,
  });

  final double atDistanceM;

  /// Positive = runner is AHEAD of the ghost by this many seconds.
  final int gapSeconds;

  /// Positive = runner is AHEAD of the ghost by this many metres.
  final int gapMetres;

  /// Runner's HR minus ghost's HR over the last interval (negative = lower).
  final int? hrDiff;
}

/// Live race against a ghost: call [update] on every progress change; it
/// returns a comparison each time an interval boundary (default 500 m) is
/// crossed.
class GhostRacer {
  GhostRacer({required this.ghost, this.intervalM = 500, double startedAtM = 0})
    : _lastIntervalIndex = (startedAtM / intervalM).floor();

  final Ghost ghost;
  final double intervalM;
  int _lastIntervalIndex;
  bool _finishedGhost = false;

  /// The latest gap, for the screen (positive = ahead).
  GhostComparison? latest;

  /// [distanceM]/[elapsed] = the runner's progress; [avgHrLastInterval] =
  /// runner's mean HR since the previous boundary.
  GhostComparison? update({
    required double distanceM,
    required Duration elapsed,
    int? avgHrLastInterval,
  }) {
    final ghostTime = ghost.timeAt(distanceM);
    final ghostDist = ghost.distanceAt(elapsed);
    if (ghostTime != null) {
      latest = GhostComparison(
        atDistanceM: distanceM,
        gapSeconds: ((ghostTime - elapsed).inMilliseconds / 1000).round(),
        gapMetres: (distanceM - ghostDist).round(),
      );
    }
    final idx = (distanceM / intervalM).floor();
    if (idx <= _lastIntervalIndex || ghostTime == null) return null;
    _lastIntervalIndex = idx;
    final mark = idx * intervalM;
    final ghostHr = ghost.avgHrBetween(mark - intervalM, mark);
    return latest = GhostComparison(
      atDistanceM: mark,
      gapSeconds: latest!.gapSeconds,
      gapMetres: latest!.gapMetres,
      hrDiff: ghostHr == null || avgHrLastInterval == null
          ? null
          : avgHrLastInterval - ghostHr,
    );
  }

  /// True exactly once: when the runner first passes the ghost's finish
  /// distance faster than the ghost did.
  bool checkBeatGhost({required double distanceM, required Duration elapsed}) {
    if (_finishedGhost || distanceM < ghost.totalDistanceM) return false;
    _finishedGhost = true;
    return elapsed < ghost.totalTime;
  }
}
