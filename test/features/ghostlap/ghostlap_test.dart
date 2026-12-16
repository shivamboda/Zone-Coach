import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/features/ghostlap/domain/ghost.dart';
import 'package:zone_coach/features/ghostlap/domain/route_geometry.dart';

const _mPerDegLat = 110540.0;

/// A rectangular loop ~[w]×[h] metres starting at (lat0, lon0), with optional
/// GPS noise (deterministic pseudo-random wobble). SIMULATED DATA.
List<LatLon> loop({
  double w = 600,
  double h = 400,
  double noiseM = 0,
  int seed = 1,
  double lat0 = 51.5,
  double lon0 = -0.12,
  double eastShiftM = 0,
}) {
  final kx = 111320 * math.cos(lat0 * math.pi / 180);
  final rnd = math.Random(seed);
  final corners = [(0.0, 0.0), (w, 0.0), (w, h), (0.0, h), (0.0, 0.0)];
  final pts = <LatLon>[];
  for (var c = 1; c < corners.length; c++) {
    final (x0, y0) = corners[c - 1];
    final (x1, y1) = corners[c];
    final len = math.sqrt(math.pow(x1 - x0, 2) + math.pow(y1 - y0, 2));
    for (var d = 0.0; d < len; d += 4) {
      final f = d / len;
      final nx = (rnd.nextDouble() - 0.5) * 2 * noiseM;
      final ny = (rnd.nextDouble() - 0.5) * 2 * noiseM;
      final x = x0 + (x1 - x0) * f + nx + eastShiftM;
      final y = y0 + (y1 - y0) * f + ny;
      pts.add((lat0 + y / _mPerDegLat, lon0 + x / kx));
    }
  }
  return pts;
}

void main() {
  group('route matching', () {
    test('same loop with ±15 m GPS noise is the same route', () {
      final a = loop(noiseM: 8, seed: 1);
      final b = loop(noiseM: 15, seed: 2);
      // In the app, lengths come from the GPS-filtered run distance.
      expect(sameRoute(a, b, lengthA: 2000, lengthB: 2015), isTrue);
    });

    test('very different lengths do not match even on the same streets', () {
      expect(sameRoute(loop(), loop(), lengthA: 2000, lengthB: 4000), isFalse);
    });

    test('same loop with an extra section (1.6 vs 2.0 km) matches', () {
      // Real case: same park loop, one run added a stretch.
      expect(sameRoute(loop(), loop(), lengthA: 1600, lengthB: 2030), isTrue);
    });

    test('same loop shifted 20 m (other side of the road) still matches', () {
      expect(sameRoute(loop(), loop(eastShiftM: 20)), isTrue);
    });

    test('a different loop from the same start does not match', () {
      expect(sameRoute(loop(), loop(w: 600, h: 900)), isFalse);
    });

    test('a run starting 1 km away does not match', () {
      expect(sameRoute(loop(), loop(lat0: 51.509)), isFalse);
    });

    test('half of the loop does not match the full loop', () {
      final full = loop();
      final half = full.sublist(0, full.length ~/ 2);
      expect(sameRoute(half, full), isFalse);
      // …but it does follow the route's start (for live auto-detection).
      expect(followsRouteStart(half.sublist(0, 60), full), isTrue);
      // A loop the other way round starts on the route's far end.
      const square = [
        (0.0, 0.0),
        (0.0, 0.01),
        (0.01, 0.01),
        (0.01, 0.0),
        (0.0, 0.0),
      ];
      final pts = resample(square, stepM: 10);
      expect(followsRouteStart(pts.sublist(0, 35), pts), isTrue);
      expect(
        followsRouteStart(pts.reversed.toList().sublist(0, 35), pts),
        isFalse,
      );
    });

    test('resampling spaces points evenly', () {
      final r = resample(loop(), stepM: 25);
      expect(r.length, closeTo(2000 / 25, 3));
    });
  });

  group('ghost alignment by distance', () {
    // Ghost ran 5:00/km (3.333 m/s) for 2 km, HR 150.
    final ghost = Ghost(
      runId: 'g',
      startedAt: DateTime(2026, 11, 24, 18),
      distanceTime: [
        for (var s = 0; s <= 600; s++) (s * 1000 / 300, Duration(seconds: s)),
      ],
      hrByTime: [for (var s = 0; s <= 600; s++) (Duration(seconds: s), 150)],
    );

    test('timeAt / distanceAt interpolate', () {
      expect(ghost.timeAt(500)!.inSeconds, 150);
      expect(ghost.distanceAt(const Duration(seconds: 300)), closeTo(1000, 1));
      expect(ghost.timeAt(5000), isNull);
    });

    test('runner 10 s faster per km is ~5 s ahead at 500 m', () {
      final racer = GhostRacer(ghost: ghost);
      GhostComparison? c;
      // Runner at 4:50/km = 3.448 m/s, HR 143.
      for (var s = 1; s <= 160 && c == null; s++) {
        c = racer.update(
          distanceM: s * 1000 / 290,
          elapsed: Duration(seconds: s),
          avgHrLastInterval: 143,
        );
      }
      expect(c, isNotNull);
      expect(c!.atDistanceM, 500);
      expect(c.gapSeconds, inInclusiveRange(4, 6));
      expect(c.gapMetres, greaterThan(0));
      expect(c.hrDiff, -7);
    });

    test('announces once per 500 m, not every update', () {
      final racer = GhostRacer(ghost: ghost);
      var count = 0;
      for (var s = 1; s <= 600; s++) {
        if (racer.update(
              distanceM: s * 1000 / 300,
              elapsed: Duration(seconds: s),
            ) !=
            null) {
          count++;
        }
      }
      expect(count, 4); // 500, 1000, 1500, 2000 m
    });

    test('beating the ghost to its finish is detected once', () {
      final racer = GhostRacer(ghost: ghost);
      expect(
        racer.checkBeatGhost(
          distanceM: 2000,
          elapsed: const Duration(seconds: 590),
        ),
        isTrue,
      );
      expect(
        racer.checkBeatGhost(
          distanceM: 2010,
          elapsed: const Duration(seconds: 593),
        ),
        isFalse,
      );
    });

    test('slower than the ghost at its finish is not a PB', () {
      final racer = GhostRacer(ghost: ghost);
      expect(
        racer.checkBeatGhost(
          distanceM: 2000,
          elapsed: const Duration(seconds: 610),
        ),
        isFalse,
      );
    });
  });
}
