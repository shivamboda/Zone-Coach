import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/database/tables.dart';
import 'package:zone_coach/features/run_session/domain/run_tracker.dart';
import 'package:zone_coach/sensors/heart_rate/heart_rate_provider.dart';
import 'package:zone_coach/sensors/location/location_fix.dart';

import '../../support/gps_track.dart';

void main() {
  final t0 = DateTime(2026, 12, 1, 7);
  Duration s(int n) => Duration(seconds: n);

  /// Feeds a track to the tracker, ticking once per fix like the real app.
  List<Split> run(RunTracker t, Iterable<LocationFix> fixes) {
    final splits = <Split>[];
    for (final f in fixes) {
      t.tick(f.timestamp);
      final (_, split) = t.addFix(f);
      if (split != null) splits.add(split);
    }
    return splits;
  }

  test('5:00/km steady run: distance, moving time, pace and splits', () {
    final t = RunTracker(startedAt: t0);
    // 3.333 m/s = 5:00 per km, for 10 minutes.
    final splits = run(
      t,
      straightTrack(start: t0, seconds: 600, speedMps: 1000 / 300),
    );
    expect(t.distanceM, closeTo(2000, 10));
    expect(t.movingTime, s(600));
    expect(t.avgPaceSecPerKm, closeTo(300, 3));
    expect(t.currentPaceSecPerKm, closeTo(300, 5));
    expect(splits, hasLength(2));
    expect(splits.first.index, 1);
    expect(splits.first.duration.inSeconds, closeTo(300, 3));
  });

  void standStill(RunTracker t, int from, int to) {
    for (var i = from; i <= to; i++) {
      t.tick(t0.add(s(i)));
      t.addFix(fixAt(t0.add(s(i)), northMetres: 180));
    }
  }

  test('default: no auto-pause — a 60 s stop keeps the clock running', () {
    final t = RunTracker(startedAt: t0);
    run(t, straightTrack(start: t0, seconds: 60));
    standStill(t, 61, 120);
    expect(t.isAutoPaused, isFalse);
    expect(t.movingTime, s(120));
    // Pace is still hidden while stopped.
    expect(t.isStopped, isTrue);
    expect(t.currentPaceSecPerKm, isNull);
  });

  test('opt-in auto-pause: a 20 s shoelace stop does not pause', () {
    final t = RunTracker(startedAt: t0, autoPauseEnabled: true);
    run(t, straightTrack(start: t0, seconds: 60));
    standStill(t, 61, 80);
    expect(t.isAutoPaused, isFalse);
    expect(t.movingTime, s(80));
  });

  test('opt-in auto-pause: pauses after 30 s standing still', () {
    final t = RunTracker(startedAt: t0, autoPauseEnabled: true);
    run(t, straightTrack(start: t0, seconds: 60));
    standStill(t, 61, 120);
    expect(t.isAutoPaused, isTrue);
    expect(t.elapsed, s(120));
    expect(t.movingTime.inSeconds, inInclusiveRange(90, 92));
  });

  test('slow walking in a small area is not auto-paused '
      '(regression from first device test)', () {
    final t = RunTracker(startedAt: t0);
    // Walking ~1 m/s around a small yard: the position wanders within a few
    // metres, but the OS reports a walking speed throughout.
    for (var i = 1; i <= 60; i++) {
      final now = t0.add(s(i));
      t.tick(now);
      t.addFix(
        LocationFix(
          timestamp: now,
          latitude: ((i % 8) - 4) / metresPerDegLat,
          longitude: 0,
          accuracyM: 5,
          speedMps: 1.0,
        ),
      );
    }
    expect(t.isAutoPaused, isFalse);
    expect(t.movingTime, s(60));
  });

  test('manual pause excludes time and distance', () {
    final t = RunTracker(startedAt: t0);
    run(t, straightTrack(start: t0, seconds: 100));
    final dist = t.distanceM;
    t.pause(t0.add(s(100)));
    // Walk 400 m while paused — must not count.
    run(
      t,
      straightTrack(start: t0.add(s(101)), seconds: 120, startMetres: 300),
    );
    t.resume(t0.add(s(300)));
    run(
      t,
      straightTrack(start: t0.add(s(300)), seconds: 100, startMetres: 700),
    );
    expect(t.distanceM - dist, closeTo(300, 6));
    expect(t.movingTime.inSeconds, closeTo(200, 2));
    expect(t.elapsed, s(400));
  });

  test('heart rate: avg/max, staleness, and paused samples ignored', () {
    final t = RunTracker(startedAt: t0);
    for (var i = 0; i < 10; i++) {
      t.addHr(
        HrSample(
          bpm: 140 + i,
          timestamp: t0.add(s(i)),
          source: HrSourceKind.ble,
        ),
      );
    }
    expect(t.avgHr, 145); // 144.5 rounds to 145
    expect(t.maxHr, 149);
    expect(t.isHrStale(t0.add(s(15))), isFalse);
    expect(t.isHrStale(t0.add(s(20))), isTrue);

    t.pause(t0.add(s(10)));
    t.addHr(
      HrSample(bpm: 200, timestamp: t0.add(s(11)), source: HrSourceKind.ble),
    );
    expect(t.maxHr, 149);
  });

  test('GPS quality: searching → good → lost', () {
    final t = RunTracker(startedAt: t0);
    expect(t.gpsQuality(t0), GpsQuality.searching);
    t.addFix(fixAt(t0, northMetres: 0));
    expect(t.gpsQuality(t0.add(s(5))), GpsQuality.good);
    expect(t.gpsQuality(t0.add(s(25))), GpsQuality.lost);
  });

  test('GPS quality: weak when only inaccurate fixes arrive', () {
    final t = RunTracker(startedAt: t0);
    t.addFix(fixAt(t0, northMetres: 0));
    t.addFix(fixAt(t0.add(s(1)), northMetres: 3, accuracyM: 50));
    expect(t.gpsQuality(t0.add(s(2))), GpsQuality.weak);
  });
}
