import 'dart:math' as math;

import '../../../sensors/location/location_fix.dart';

/// A position on a route (latitude, longitude).
typedef LatLon = (double, double);

/// Flat-earth projection around a reference point — accurate to centimetres
/// over the few kilometres of a run, and much cheaper than haversine for the
/// thousands of point-to-segment checks route matching needs.
class LocalProjection {
  LocalProjection(LatLon origin)
    : _lat0 = origin.$1,
      _lon0 = origin.$2,
      _kx = 111320 * math.cos(origin.$1 * math.pi / 180);

  final double _lat0;
  final double _lon0;
  final double _kx;
  static const _ky = 110540.0;

  (double, double) toXY(LatLon p) =>
      ((p.$2 - _lon0) * _kx, (p.$1 - _lat0) * _ky);
}

double _segmentDistance(
  (double, double) p,
  (double, double) a,
  (double, double) b,
) {
  final dx = b.$1 - a.$1;
  final dy = b.$2 - a.$2;
  final len2 = dx * dx + dy * dy;
  var t = len2 == 0 ? 0.0 : ((p.$1 - a.$1) * dx + (p.$2 - a.$2) * dy) / len2;
  t = t.clamp(0.0, 1.0);
  final cx = a.$1 + t * dx - p.$1;
  final cy = a.$2 + t * dy - p.$2;
  return math.sqrt(cx * cx + cy * cy);
}

/// Points every [stepM] metres along a path, so routes recorded with
/// different GPS sampling can be compared fairly.
List<LatLon> resample(List<LatLon> path, {double stepM = 25}) {
  if (path.length < 2) return List.of(path);
  final out = <LatLon>[path.first];
  var carry = 0.0;
  for (var i = 1; i < path.length; i++) {
    final a = path[i - 1];
    final b = path[i];
    final seg = haversineM(a.$1, a.$2, b.$1, b.$2);
    if (seg == 0) continue;
    var pos = stepM - carry;
    while (pos <= seg) {
      final f = pos / seg;
      out.add((a.$1 + (b.$1 - a.$1) * f, a.$2 + (b.$2 - a.$2) * f));
      pos += stepM;
    }
    carry = seg - (pos - stepM);
  }
  return out;
}

/// Route length ignoring GPS zig-zag: only counts moves of at least
/// [minStepM] from the last counted point (like the live distance filter).
double routeLength(List<LatLon> path, {double minStepM = 20}) {
  if (path.length < 2) return 0;
  var d = 0.0;
  var anchor = path.first;
  for (final p in path.skip(1)) {
    final step = haversineM(anchor.$1, anchor.$2, p.$1, p.$2);
    if (step >= minStepM) {
      d += step;
      anchor = p;
    }
  }
  return d + haversineM(anchor.$1, anchor.$2, path.last.$1, path.last.$2);
}

double pathLength(List<LatLon> path) {
  var d = 0.0;
  for (var i = 1; i < path.length; i++) {
    d += haversineM(path[i - 1].$1, path[i - 1].$2, path[i].$1, path[i].$2);
  }
  return d;
}

/// Share of [a]'s points (resampled) lying within [corridorM] of path [b].
double overlapFraction(
  List<LatLon> a,
  List<LatLon> b, {
  double corridorM = 35,
  double stepM = 25,
}) {
  if (a.isEmpty || b.length < 2) return 0;
  final proj = LocalProjection(a.first);
  final ra = resample(a, stepM: stepM).map(proj.toXY).toList();
  final bb = b.map(proj.toXY).toList();
  var inside = 0;
  for (final p in ra) {
    for (var i = 1; i < bb.length; i++) {
      if (_segmentDistance(p, bb[i - 1], bb[i]) <= corridorM) {
        inside++;
        break;
      }
    }
  }
  return inside / ra.length;
}

/// Thresholds for deciding two runs are "the same route".
class RouteMatchRules {
  const RouteMatchRules({
    this.maxStartGapM = 150,
    this.maxLengthDiff = 0.4,
    this.corridorM = 35,
    this.minOverlap = 0.85,
  });

  final double maxStartGapM;

  /// Allowed difference in total length, as a fraction of the longer run
  /// (0.4: the shorter run is at least 60 % of the longer). Generous on
  /// purpose: on a loop you often add or skip a section. The two-way
  /// overlap check below is what proves it is the same course.
  final double maxLengthDiff;
  final double corridorM;

  /// Required overlap in *both* directions, so a short run that happens to
  /// lie along part of a long route isn't matched to it.
  final double minOverlap;
}

/// True when [a] and [b] are recordings of the same course, tolerating
/// typical GPS drift (tens of metres) and small detours.
/// [lengthA]/[lengthB] should be the runs' filtered distances when known —
/// more reliable than measuring a noisy GPS line.
bool sameRoute(
  List<LatLon> a,
  List<LatLon> b, {
  double? lengthA,
  double? lengthB,
  RouteMatchRules rules = const RouteMatchRules(),
}) {
  if (a.length < 2 || b.length < 2) return false;
  final startGap = haversineM(a.first.$1, a.first.$2, b.first.$1, b.first.$2);
  if (startGap > rules.maxStartGapM) return false;
  final la = lengthA ?? routeLength(a);
  final lb = lengthB ?? routeLength(b);
  if (la == 0 || lb == 0) return false;
  if ((la - lb).abs() / math.max(la, lb) > rules.maxLengthDiff) return false;
  return overlapFraction(a, b, corridorM: rules.corridorM) >=
          rules.minOverlap &&
      overlapFraction(b, a, corridorM: rules.corridorM) >= rules.minOverlap;
}

/// The first [metres] of [path].
List<LatLon> headOf(List<LatLon> path, double metres) {
  var d = 0.0;
  for (var i = 1; i < path.length; i++) {
    d += haversineM(path[i - 1].$1, path[i - 1].$2, path[i].$1, path[i].$2);
    if (d >= metres) return path.sublist(0, i + 1);
  }
  return path;
}

/// The last [metres] of [path].
List<LatLon> tailOf(List<LatLon> path, double metres) =>
    headOf(path.reversed.toList(), metres).reversed.toList();

/// While running: does the start of the current run follow [route]'s start?
/// Used to auto-pick a ghost after the first few hundred metres.
///
/// Compared with the same stretch of [route] only, not all of it: running a
/// loop the other way round lies on the route too, but on its far end.
bool followsRouteStart(
  List<LatLon> current,
  List<LatLon> route, {
  RouteMatchRules rules = const RouteMatchRules(),
}) {
  if (current.length < 2 || route.length < 2) return false;
  final startGap = haversineM(
    current.first.$1,
    current.first.$2,
    route.first.$1,
    route.first.$2,
  );
  if (startGap > rules.maxStartGapM) return false;
  final head = headOf(route, pathLength(current) * 1.15 + rules.maxStartGapM);
  return overlapFraction(current, head, corridorM: rules.corridorM) >=
      rules.minOverlap;
}
