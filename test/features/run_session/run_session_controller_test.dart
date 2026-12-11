// Test fakes keep their stream controllers open for the test's lifetime.
// ignore_for_file: close_sinks
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/core/database/app_database.dart';
import 'package:zone_coach/core/utils/activity.dart';
import 'package:zone_coach/features/run_session/application/run_session_controller.dart';
import 'package:zone_coach/features/run_session/data/run_recorder.dart';
import 'package:zone_coach/features/run_session/domain/run_tracker.dart';
import 'package:zone_coach/features/settings/data/settings_repository.dart';
import 'package:zone_coach/features/ghostlap/data/route_repository.dart';
import 'package:zone_coach/sensors/heart_rate/heart_rate_provider.dart';
import 'package:zone_coach/sensors/location/location_fix.dart';
import 'package:zone_coach/sensors/location/location_source.dart';

import '../../support/gps_track.dart';
import '../../support/test_database.dart';
import 'spoken_and_queue_test.dart' show FakeVoice;

class FakeLocation implements LocationSource {
  final fixes = StreamController<LocationFix>.broadcast();
  LocationReadiness readiness = LocationReadiness.ready;
  bool? background;

  @override
  Future<LocationReadiness> check({bool request = false}) async => readiness;
  @override
  Stream<LocationFix> track({required bool background}) {
    this.background = background;
    return fixes.stream;
  }

  bool keptAlive = false;
  @override
  Stream<LocationFix> keepAlive() {
    keptAlive = true;
    return fixes.stream;
  }

  @override
  Future<void> openAppSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
}

class FakeHr implements HeartRateProvider {
  final _samples = StreamController<HrSample>.broadcast();
  final _states = StreamController<SensorState>.broadcast();
  bool started = false;

  void emit(int bpm, DateTime t) =>
      _samples.add(HrSample(bpm: bpm, timestamp: t, source: HrSourceKind.ble));

  @override
  HrSourceKind get kind => HrSourceKind.ble;
  @override
  Stream<HrSample> get samples => _samples.stream;
  @override
  Stream<SensorState> get states => _states.stream;
  @override
  SensorState get state => const SensorState(SensorStatus.connected);
  @override
  Future<void> start() async => started = true;
  @override
  Future<void> stop() async => started = false;
}

class NoopTimer implements Timer {
  @override
  void cancel() {}
  @override
  bool get isActive => true;
  @override
  int get tick => 0;
}

void main() {
  late AppDatabase db;
  late FakeLocation location;
  late FakeHr hr;
  late FakeVoice voice;
  late DateTime now;
  late RunSessionController c;
  late SettingsRepository settings;
  final t0 = DateTime(2026, 12, 1, 7);

  RunSessionController build({bool withSensor = true}) => RunSessionController(
    location: location,
    recorder: RunRecorder(db),
    settings: settings,
    voice: voice,
    heartRateFactory: (s) => withSensor ? hr : null,
    routes: RouteRepository(db),
    clock: () => now,
    timerFactory: (_, _) => NoopTimer(),
  );

  /// Advance one simulated second: GPS fix + HR sample + tick.
  Future<void> second(int i, {double speed = 3.0, int? bpm = 150}) async {
    now = t0.add(Duration(seconds: i));
    location.fixes.add(fixAt(now, northMetres: i * speed));
    if (bpm != null) hr.emit(bpm, now);
    await pumpEventQueue();
    c.tick();
  }

  setUp(() {
    db = newTestDatabase();
    settings = SettingsRepository(db);
    location = FakeLocation();
    hr = FakeHr();
    voice = FakeVoice();
    now = t0;
  });

  tearDown(() async {
    await db.close();
  });

  test('refuses to start without location permission', () async {
    location.readiness = LocationReadiness.deniedForever;
    c = build();
    expect(await c.start(), StartProblem.locationBlocked);
    expect(c.state.value.phase, RunPhase.idle);
    expect(await db.select(db.runs).get(), isEmpty);
  });

  test('full run: records, saves incrementally, completes', () async {
    c = build();
    expect(await c.start(), StartProblem.none);
    expect(c.state.value.phase, RunPhase.running);
    expect(location.background, isTrue);
    expect(hr.started, isTrue);

    for (var i = 1; i <= 12; i++) {
      await second(i);
    }
    await pumpEventQueue();
    // After 12 ticks with saveEvery = 5, data has been saved twice.
    final midRun = await db.select(db.runs).getSingle();
    expect(midRun.status, RunStatus.recording);
    expect(midRun.distanceM, greaterThan(20));
    expect(midRun.avgHr, 150);
    expect(await db.select(db.gpsPoints).get(), hasLength(10));

    final id = await c.stop();
    final run = await db.select(db.runs).getSingle();
    expect(run.id, id);
    expect(run.status, RunStatus.completed);
    expect(run.endedAt, t0.add(const Duration(seconds: 12)));
    expect(run.distanceM, closeTo(36, 6));
    expect(run.hrSource, HrSourceKind.ble);
    expect(await db.select(db.gpsPoints).get(), hasLength(12));
    expect(await db.select(db.hrSamples).get(), hasLength(12));
    expect(c.state.value.phase, RunPhase.finished);
    expect(hr.started, isFalse);
  });

  test(
    'treadmill run: no GPS, time and HR recorded, distance typed in',
    () async {
      await settings.setIndoor(true);
      c = build();
      expect(await c.start(), StartProblem.none);
      expect(c.state.value.indoor, isTrue);
      expect(location.keptAlive, isTrue);
      expect(location.background, isNull); // GPS tracking never started

      for (var i = 1; i <= 10; i++) {
        now = t0.add(Duration(seconds: i));
        hr.emit(140, now);
        await pumpEventQueue();
        c.tick();
      }
      final id = await c.stop();
      var run = await db.select(db.runs).getSingle();
      expect(run.indoor, isTrue);
      expect(run.distanceM, 0);
      expect(run.movingTimeMs, 10000);
      expect(run.avgHr, 140);
      expect(await db.select(db.gpsPoints).get(), isEmpty);
      expect(voice.spoken.last, 'Run finished. Time 10 seconds.');

      // The runner types the treadmill distance; later saves must not undo it.
      await RunRecorder(db).setDistance(id!, 1500);
      await c.dispose();
      run = await db.select(db.runs).getSingle();
      expect(run.distanceM, 1500);
    },
  );

  test('elliptical: saved with its machine, said as a workout', () async {
    await settings.setIndoor(true);
    await settings.setMachine(IndoorMachine.elliptical);
    c = build();
    await c.start();
    expect(c.state.value.machine, IndoorMachine.elliptical);
    for (var i = 1; i <= 20; i++) {
      await second(i, bpm: 170);
    }
    expect(c.startRecovery(RecoveryMode.active), isTrue);
    await pumpEventQueue();
    c.cancelRecovery(announce: false);
    final id = await c.stop();
    await pumpEventQueue();
    final run = await db.select(db.runs).getSingle();
    expect(run.machine, IndoorMachine.elliptical);
    expect(run.isRunning, isFalse);
    expect(voice.spoken.first, 'Workout started.');
    expect(
      voice.spoken,
      contains('Recovery test started. Keep moving, nice and easy.'),
    );
    expect(voice.spoken.last, startsWith('Workout finished.'));

    // Picked the wrong machine: corrected on the summary screen.
    await RunRecorder(db).setMachine(id!, IndoorMachine.bike);
    expect(
      (await db.select(db.runs).getSingle()).indoorMachine,
      IndoorMachine.bike,
    );
  });

  test('outdoor runs ignore the remembered indoor machine', () async {
    await settings.setMachine(IndoorMachine.bike);
    c = build();
    await c.start();
    await c.stop();
    final run = await db.select(db.runs).getSingle();
    expect(run.machine, isNull);
    expect(run.indoorMachine, isNull);
    expect(run.isRunning, isTrue);
  });

  test('announces start and the first kilometre split', () async {
    c = build();
    await c.start();
    for (var i = 1; i <= 301; i++) {
      await second(i, speed: 1000 / 300);
    }
    await pumpEventQueue();
    expect(voice.spoken.first, 'Run started.');
    expect(
      voice.spoken.any((s) => s.startsWith('1 kilometre. Split 5 ')),
      isTrue,
      reason: voice.spoken.join(' | '),
    );
  });

  test('says when the heart-rate signal is lost and comes back', () async {
    c = build();
    await c.start();
    for (var i = 1; i <= 5; i++) {
      await second(i);
    }
    for (var i = 6; i <= 20; i++) {
      await second(i, bpm: null); // sensor silent for 15 s
    }
    expect(c.state.value.hrStale, isTrue);
    await second(21);
    await pumpEventQueue();
    expect(voice.spoken, contains('Heart rate signal lost.'));
    expect(voice.spoken.last, 'Heart rate signal back.');
  });

  test('without a sensor the run still records and says so', () async {
    c = build(withSensor: false);
    await c.start();
    await second(1, bpm: null);
    await pumpEventQueue();
    expect(voice.spoken, contains('No heart rate sensor selected.'));
    expect(voice.clipsPlayed, anyElement(equals(['no_sensor'])));
    expect(c.state.value.hasSensor, isFalse);
  });

  test('pause stops distance; resume continues', () async {
    c = build();
    await c.start();
    for (var i = 1; i <= 10; i++) {
      await second(i);
    }
    await c.pause();
    final d = c.state.value.distanceM;
    expect(c.state.value.phase, RunPhase.paused);
    for (var i = 11; i <= 30; i++) {
      await second(i);
    }
    expect(c.state.value.distanceM, d);
    c.resume();
    for (var i = 31; i <= 40; i++) {
      await second(i);
    }
    expect(c.state.value.distanceM, greaterThan(d + 20));
  });

  test(
    'crash recovery: an unfinished run can be saved with real totals',
    () async {
      c = build();
      await c.start();
      for (var i = 1; i <= 10; i++) {
        await second(i);
      }
      await pumpEventQueue();
      // Simulate the app being killed: no stop(), new recorder instance.
      final recorder = RunRecorder(db);
      final unfinished = await recorder.findUnfinished();
      expect(unfinished, isNotNull);
      await recorder.recoverUnfinished(unfinished!);
      final run = await db.select(db.runs).getSingle();
      expect(run.status, RunStatus.completed);
      expect(run.endedAt, isNotNull);
      expect(run.distanceM, greaterThan(20));
    },
  );

  test('discarding a finished run deletes it and its samples', () async {
    c = build();
    await c.start();
    for (var i = 1; i <= 6; i++) {
      await second(i);
    }
    await c.stop();
    await c.discardFinished();
    expect(await db.select(db.runs).get(), isEmpty);
    expect(await db.select(db.gpsPoints).get(), isEmpty);
    expect(c.state.value.phase, RunPhase.idle);
  });

  test(
    'Zone Coach: announces target, then "ease off" when above zone',
    () async {
      await settings.setAge(30); // max 187 â†’ zone 2 = 112â€“130 bpm
      await settings.setTargetZone(2);
      c = build();
      await c.start();
      for (var i = 1; i <= 30; i++) {
        await second(i, bpm: 125);
      }
      expect(c.state.value.targetZone, 2);
      expect(c.state.value.currentZone, 2);
      for (var i = 31; i <= 70; i++) {
        await second(i, bpm: 160);
      }
      await pumpEventQueue();
      expect(voice.spoken, contains('Zone coach is on. Target, zone 2.'));
      expect(
        voice.spoken,
        contains('Above your zone. Ease off, and give it a minute to settle.'),
      );
      expect(voice.clipsPlayed, anyElement(equals(['zone_above'])));
      expect(c.state.value.currentZone, 4);
    },
  );

  group('Changing zone mid-run', () {
    test('new target is used, said, and kept out of Settings', () async {
      await settings.setAge(30); // zone 2 = 112-130, zone 4 = 149-168
      await settings.setTargetZone(2);
      c = build();
      await c.start();
      for (var i = 1; i <= 200; i++) {
        await second(i, bpm: 160);
      }
      expect(c.canChangeZone, isTrue);
      c.changeTargetZone(4);
      voice.spoken.clear();
      for (var i = 201; i <= 300; i++) {
        await second(i, bpm: 160);
      }
      await pumpEventQueue();
      expect(c.state.value.targetZone, 4);
      expect(voice.clipsPlayed, anyElement(equals(['zone_changed_4'])));
      // 160 bpm is inside zone 4: no "ease off" any more.
      expect(voice.spoken.where((s) => s.contains('Above your zone')), isEmpty);
      // Only this run: the default stays zone 2.
      expect((await settings.getZoneSettings()).targetZone, 2);
    });

    test('coach can be turned off and back on', () async {
      await settings.setAge(30);
      await settings.setTargetZone(2);
      c = build();
      await c.start();
      await second(1, bpm: 120);
      c.changeTargetZone(0);
      await second(2, bpm: 120);
      await pumpEventQueue();
      expect(c.state.value.targetZone, isNull);
      expect(voice.clipsPlayed, anyElement(equals(['coach_off'])));
      c.changeTargetZone(3);
      await second(3, bpm: 120);
      expect(c.state.value.targetZone, 3);
    });

    test('not possible without a sensor or without zones', () async {
      await settings.setTargetZone(2);
      c = build(); // no age: no zones
      await c.start();
      expect(c.canChangeZone, isFalse);
      c.changeTargetZone(4);
      expect(c.state.value.targetZone, isNull);
    });
  });

  test('Zone Coach stays silent when turned off', () async {
    await settings.setAge(30);
    await settings.setTargetZone(0);
    c = build();
    await c.start();
    for (var i = 1; i <= 60; i++) {
      await second(i, bpm: 170);
    }
    await pumpEventQueue();
    expect(voice.spoken.where((s) => s.contains('zone')), isEmpty);
    expect(c.state.value.targetZone, isNull);
    // Zones are still known, so the current zone is still shown
    // (170 bpm â‰¥ 168 = zone 5 start for max 187).
    expect(c.state.value.currentZone, 5);
  });

  test('Recovery test: start, 1-minute call-out, result saved', () async {
    c = build();
    await c.start();
    for (var i = 1; i <= 20; i++) {
      await second(i, bpm: 180);
    }
    expect(c.startRecovery(RecoveryMode.passive), isTrue);
    expect(c.state.value.recovery?.startHr, 180);
    // Heart rate falls 180 â†’ 155 at 60 s â†’ 140 at 120 s.
    for (var i = 21; i <= 145; i++) {
      final t = i - 20;
      final bpm = t <= 60
          ? 180 - (25 * t / 60).round()
          : 155 - (15 * (t - 60) / 60).round();
      await second(i, bpm: bpm);
    }
    await pumpEventQueue();
    expect(c.state.value.recovery, isNull);
    final saved = await db.select(db.recoverySessions).getSingle();
    expect(saved.startHr, 180);
    expect(saved.hr60, 155);
    expect(saved.hr120, 140);
    expect(saved.status, RecoveryStatus.complete);
    expect(saved.runId, c.state.value.runId);
    // The 2 minutes standing still are not run time, and the run is left
    // paused for Finish (or Resume).
    expect(c.state.value.movingTime.inSeconds, inInclusiveRange(19, 21));
    expect(c.state.value.phase, RunPhase.paused);
    expect(voice.spoken, contains(startsWith('One minute.')));
    expect(
      voice.clipsPlayed,
      anyElement(equals(['rec_complete', 'rec_drop1_25', 'rec_drop2_40'])),
    );
  });

  test('Cancelling a recovery test starts the run clock again', () async {
    c = build();
    await c.start();
    for (var i = 1; i <= 20; i++) {
      await second(i, bpm: 180);
    }
    expect(c.startRecovery(RecoveryMode.active), isTrue);
    for (var i = 21; i <= 40; i++) {
      await second(i, bpm: 170);
    }
    c.cancelRecovery();
    for (var i = 41; i <= 60; i++) {
      await second(i, bpm: 170);
    }
    // 20 s before the test + 20 s after it; the 20 s of test are not run.
    expect(c.state.value.movingTime.inSeconds, inInclusiveRange(39, 41));
    expect(c.state.value.phase, RunPhase.running);
  });

  test('Recovery test cannot start without recent heart rate', () async {
    c = build(withSensor: false);
    await c.start();
    await second(1, bpm: null);
    expect(c.startRecovery(RecoveryMode.active), isFalse);
  });

  group('GhostLap', () {
    /// Records a 1.2 km run north from the same start, at [secPerKm] pace.
    Future<String?> recordRun(DateTime start, double secPerKm, int bpm) async {
      now = start;
      await c.start();
      final speed = 1000 / secPerKm;
      final secs = (1200 / speed).ceil();
      for (var i = 1; i <= secs; i++) {
        now = start.add(Duration(seconds: i));
        location.fixes.add(fixAt(now, northMetres: i * speed));
        hr.emit(bpm, now);
        await pumpEventQueue();
        c.tick();
      }
      final id = await c.stop();
      // Route matching runs in the background after stop.
      await pumpEventQueue(times: 200);
      c.reset();
      return id;
    }

    test(
      'two runs on a course make a route; the third races the ghost',
      () async {
        c = build();
        await recordRun(DateTime(2026, 11, 24, 18), 300, 160);
        expect(await db.select(db.routes).get(), isEmpty);
        await recordRun(DateTime(2026, 11, 26, 18), 310, 158);
        final routes = await db.select(db.routes).get();
        expect(routes, hasLength(1));
        final runs = await db.select(db.runs).get();
        expect(runs.every((r) => r.routeId == routes.single.id), isTrue);

        voice.spoken.clear();
        voice.clipsPlayed.clear();
        // Third run: 4:50/km, faster than the best (5:00/km on Tue 24 Nov).
        await recordRun(DateTime(2026, 11, 30, 18), 290, 150);
        expect(voice.spoken, contains('Racing your best time on this route.'));
        final ahead = voice.spoken.where(
          (s) => s.contains('ahead of your ghost'),
        );
        expect(ahead, isNotEmpty, reason: voice.spoken.join(' | '));
        expect(
          voice.spoken,
          contains(contains('heart rate is 10 beats lower')),
        );
      },
    );

    test('a picked run is raced from the start, then cleared', () async {
      c = build();
      final first = await recordRun(DateTime(2026, 11, 24, 18), 300, 160);
      await settings.setGhostNextRun(first);
      voice.spoken.clear();
      await recordRun(DateTime(2026, 11, 28, 18), 320, 150);
      expect(voice.spoken, contains(startsWith('Racing your ghost from')));
      expect(voice.spoken, contains(contains('behind your ghost')));
      expect((await settings.getGhostSettings()).nextRunId, isNull);
    });

    test('GhostLap off: no ghost announcements', () async {
      c = build();
      final first = await recordRun(DateTime(2026, 11, 24, 18), 300, 160);
      await settings.setGhostNextRun(first);
      await settings.setGhostEnabled(false);
      voice.spoken.clear();
      await recordRun(DateTime(2026, 11, 28, 18), 320, 150);
      expect(voice.spoken.where((s) => s.contains('ghost')), isEmpty);
    });
  });
  test('GPS quality is reported in state', () async {
    c = build();
    await c.start();
    expect(c.state.value.gps, GpsQuality.searching);
    await second(1);
    expect(c.state.value.gps, GpsQuality.good);
  });
}
