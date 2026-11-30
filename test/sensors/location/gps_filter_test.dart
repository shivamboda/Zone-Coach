import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/sensors/location/gps_filter.dart';
import 'package:zone_coach/sensors/location/location_fix.dart';

import '../../support/gps_track.dart';

void main() {
  final t0 = DateTime(2026, 12, 1, 7);

  test('haversine: 1 degree of latitude ≈ 111.2 km', () {
    expect(haversineM(0, 0, 1, 0), closeTo(111195, 5));
    // London → Paris ≈ 343.5 km
    expect(
      haversineM(51.5074, -0.1278, 48.8566, 2.3522),
      closeTo(343.5e3, 1e3),
    );
  });

  test('straight 1 km run measures ~1 km', () {
    final f = GpsFilter();
    for (final fix in straightTrack(start: t0, seconds: 333)) {
      f.add(fix);
    }
    expect(f.totalDistanceM, closeTo(999, 5));
  });

  test('standing still with jitter adds ~no distance', () {
    final f = GpsFilter();
    // 5 minutes of ±2 m wander around one spot.
    for (var i = 0; i < 300; i++) {
      final wobble = (i % 4 - 1.5) * 1.3;
      f.add(
        fixAt(
          t0.add(Duration(seconds: i)),
          northMetres: wobble,
          eastMetres: -wobble,
          accuracyM: 8,
        ),
      );
    }
    expect(f.totalDistanceM, lessThan(5));
  });

  test('worse jitter at poor accuracy still adds ~no distance', () {
    final f = GpsFilter();
    // ±5 m wander with a reported 15 m accuracy (e.g. under trees).
    for (var i = 0; i < 300; i++) {
      final wobble = (i % 4 - 1.5) * 3.3;
      f.add(
        fixAt(
          t0.add(Duration(seconds: i)),
          northMetres: wobble,
          eastMetres: wobble / 2,
          accuracyM: 15,
        ),
      );
    }
    expect(f.totalDistanceM, lessThan(15));
  });

  test('OS-reported zero speed counts as standing still', () {
    final f = GpsFilter();
    f.add(fixAt(t0, northMetres: 0));
    final d = f.add(
      LocationFix(
        timestamp: t0.add(const Duration(seconds: 1)),
        latitude: 6 / metresPerDegLat,
        longitude: 0,
        accuracyM: 4,
        speedMps: 0.1,
      ),
    );
    expect(d.addedDistanceM, 0);
  });

  test('slow walking (1.2 m/s) is still counted', () {
    final f = GpsFilter();
    for (final fix in straightTrack(start: t0, seconds: 100, speedMps: 1.2)) {
      f.add(fix);
    }
    expect(f.totalDistanceM, closeTo(120, 6));
  });

  test('rejects low-accuracy fixes', () {
    final f = GpsFilter();
    final d = f.add(fixAt(t0, northMetres: 0, accuracyM: 60));
    expect(d.rejection, FixRejection.lowAccuracy);
    expect(f.lastAccepted, isNull);
  });

  test('rejects a single GPS jump and keeps going', () {
    final f = GpsFilter();
    final track = straightTrack(start: t0, seconds: 20);
    for (final fix in track.take(10)) {
      f.add(fix);
    }
    // 200 m sideways spike for one second.
    final spike = f.add(
      fixAt(
        t0.add(const Duration(milliseconds: 9500)),
        northMetres: 28,
        eastMetres: 200,
      ),
    );
    expect(spike.rejection, FixRejection.implausibleSpeed);
    for (final fix in track.skip(10)) {
      f.add(fix);
    }
    expect(f.totalDistanceM, closeTo(60, 5));
  });

  test('re-anchors after persistent jumps without counting the gap', () {
    final f = GpsFilter();
    f.add(fixAt(t0, northMetres: 0));
    // Device suddenly reports positions 1 km away, consistently.
    for (var i = 1; i <= 6; i++) {
      f.add(fixAt(t0.add(Duration(seconds: i)), northMetres: 1000 + i * 3.0));
    }
    expect(f.totalDistanceM, lessThan(20));
  });

  test('rejects out-of-order fixes', () {
    final f = GpsFilter();
    f.add(fixAt(t0.add(const Duration(seconds: 5)), northMetres: 0));
    final d = f.add(fixAt(t0, northMetres: 3));
    expect(d.rejection, FixRejection.outOfOrder);
  });

  test('breakSegment does not count distance moved during a pause', () {
    final f = GpsFilter();
    for (final fix in straightTrack(start: t0, seconds: 10)) {
      f.add(fix);
    }
    final before = f.totalDistanceM;
    f.breakSegment();
    // Resume 500 m further on.
    for (final fix in straightTrack(
      start: t0.add(const Duration(minutes: 5)),
      seconds: 10,
      startMetres: 530,
    )) {
      f.add(fix);
    }
    expect(f.totalDistanceM - before, closeTo(30, 4));
  });
}
