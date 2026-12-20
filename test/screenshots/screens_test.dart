// Renders app screens with SAMPLE data to PNG files for design review and
// README screenshots. Not a regular test: skipped unless SCREENSHOTS=1.
//
//   $env:SCREENSHOTS=1; flutter test test/screenshots --update-goldens
//
// Output: test/screenshots/goldens/*.png (git-ignored).
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' hide isNull;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zone_coach/app/app.dart';
import 'package:zone_coach/app/providers.dart';
import 'package:zone_coach/core/database/app_database.dart';
import 'package:zone_coach/core/design_system/app_theme.dart';
import 'package:zone_coach/features/run_session/application/run_session_controller.dart';
import 'package:zone_coach/features/run_session/data/run_recorder.dart';
import 'package:zone_coach/features/run_session/domain/run_tracker.dart';
import 'package:zone_coach/features/run_session/presentation/live_run_view.dart';
import 'package:zone_coach/features/settings/data/settings_repository.dart';
import 'package:zone_coach/features/zone_coach/domain/hr_zones.dart';
import 'package:zone_coach/features/zone_coach/domain/zone_coach.dart';
import 'package:zone_coach/sensors/heart_rate/heart_rate_provider.dart';

import '../features/run_session/run_session_controller_test.dart'
    show FakeLocation, NoopTimer;
import '../features/run_session/spoken_and_queue_test.dart' show FakeVoice;
import '../support/test_database.dart';

import 'package:zone_coach/features/run_session/presentation/widgets/zone_change_sheet.dart';

final _enabled = Platform.environment['SCREENSHOTS'] == '1';
final _theme = Platform.environment['THEME'] ?? 'light';
final _prefix = Platform.environment['FIRST_RUN'] == '1'
    ? 'new_$_theme'
    : _theme;
final _now = DateTime(2026, 12, 3, 19, 5);

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? r'C:\src\flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String name) async =>
      ByteData.sublistView(await File('$dir/$name').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black', 'light']) {
    roboto.addFont(f('roboto-$w.ttf'));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(f('materialicons-regular.otf'));
  await icons.load();
}

/// A ~2 km loop (SAMPLE DATA).
List<(double, double)> _loop(double wobble, int seed) {
  final rnd = math.Random(seed);
  const lat0 = 51.5, lon0 = -0.12;
  final kx = 111320 * math.cos(lat0 * math.pi / 180);
  final pts = <(double, double)>[];
  for (var i = 0; i < 660; i++) {
    final a = i / 660 * 2 * math.pi;
    final x =
        380 * math.cos(a) +
        90 * math.cos(3 * a) +
        wobble * (rnd.nextDouble() - .5);
    final y =
        250 * math.sin(a) +
        60 * math.sin(2 * a) +
        wobble * (rnd.nextDouble() - .5);
    pts.add((lat0 + y / 110540, lon0 + x / kx));
  }
  return pts;
}

Future<void> _seed(AppDatabase db) async {
  final s = SettingsRepository(db);
  await s.setAge(30);
  await s.setTargetZone(2);
  if (Platform.environment['THEME'] == 'dark') {
    await s.setThemeMode(ThemeMode.dark);
  }
  await s.setSensor(
    SavedSensor(
      id: 'x',
      name: Platform.environment['SENSOR_NAME'] ?? 'Google Fitbit Air',
    ),
  );
  final route = await db
      .into(db.routes)
      .insertReturning(
        RoutesCompanion.insert(
          name: 'Park loop',
          distanceM: 2010,
          startLatitude: 51.5,
          startLongitude: -0.11,
        ),
      );
  final paces = [345.0, 338, 332, 336, 326, 330];
  for (var r = 0; r < paces.length; r++) {
    final start = _now.subtract(Duration(days: 12 - r * 2, hours: 1));
    final pace = paces[r];
    final pts = _loop(8, r);
    final secs = (2010 / 1000 * pace).round();
    final id = await insertRun(
      db,
      startedAt: start,
      distanceM: 2010,
      movingTimeMs: secs * 1000,
      routeId: r == 0 ? null : route.id,
    );
    await (db.update(db.runs)..where((x) => x.id.equals(id))).write(
      RunsCompanion(
        elapsedTimeMs: Value(secs * 1000),
        avgHr: Value(148 - r * 2),
        maxHr: Value(168 - r),
      ),
    );
    await db.batch((b) {
      for (var i = 0; i < pts.length; i++) {
        final t = start.add(
          Duration(milliseconds: (secs * 1000 * i / pts.length).round()),
        );
        b.insert(
          db.gpsPoints,
          GpsPointsCompanion.insert(
            runId: id,
            seq: i,
            timestamp: t,
            latitude: pts[i].$1,
            longitude: pts[i].$2,
            accuracyM: 5,
            distanceM: 2010 * i / pts.length,
            accepted: true,
          ),
        );
      }
      for (var i = 0; i < secs; i++) {
        b.insert(
          db.hrSamples,
          HrSamplesCompanion.insert(
            runId: id,
            seq: i,
            timestamp: start.add(Duration(seconds: i)),
            bpm: (120 + 30 * math.min(1, i / 180) + 6 * math.sin(i / 40))
                .round(),
            source: HrSourceKind.ble,
          ),
        );
      }
    });
  }
  final drops = [
    (19, 31),
    (21, 34),
    (20, 33),
    (24, 37),
    (23, 38),
    (26, 41),
    (27, 42),
    (25, 40),
  ];
  for (var i = 0; i < drops.length; i++) {
    await db
        .into(db.recoverySessions)
        .insert(
          RecoverySessionsCompanion.insert(
            startedAt: _now.subtract(Duration(days: 30 - i * 4)),
            // Two old mid-run tests, then checks after runs, mostly from
            // zone 5.
            mode: i < 2 ? RecoveryMode.passive : RecoveryMode.afterRun,
            status: RecoveryStatus.complete,
            startHr: i == 4 ? 158 : 178,
            hr60: Value((i == 4 ? 158 : 178) - drops[i].$1),
            hr120: Value((i == 4 ? 158 : 178) - drops[i].$2),
            hrSource: HrSourceKind.ble,
          ),
        );
  }
}

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDatabase());
  tearDown(() => db.close());

  void phone(WidgetTester tester) {
    // SIZE=411x914 renders another screen size (a Pixel 7a).
    final size = (Platform.environment['SIZE'] ?? '390x844')
        .split('x')
        .map(double.parse)
        .toList();
    tester.view.physicalSize = Size(size[0] * 3, size[1] * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.runAsync(() async {
      await _loadFonts();
      // FIRST_RUN=1: a brand-new install, nothing saved.
      if (Platform.environment['FIRST_RUN'] != '1') await _seed(db);
    });
    final location = FakeLocation();
    final voice = FakeVoice();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => _now),
          locationSourceProvider.overrideWithValue(location),
          voiceOutputProvider.overrideWithValue(voice),
          runSessionProvider.overrideWith(
            (ref) => RunSessionController(
              location: location,
              recorder: RunRecorder(db),
              settings: SettingsRepository(db),
              voice: voice,
              heartRateFactory: (_) => null,
              clock: () => _now,
              timerFactory: (_, _) => NoopTimer(),
            ),
          ),
        ],
        child: const ZoneCoachApp(),
      ),
    );
    await settle(tester);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester);
    await expectLater(
      find.byType(MaterialApp).first,
      matchesGoldenFile('goldens/${_prefix}_$name.png'),
    );
  }

  final firstRun = Platform.environment['FIRST_RUN'] == '1';

  testWidgets('first launch (empty app)', (tester) async {
    phone(tester);
    // A new install follows the phone's light/dark setting.
    tester.platformDispatcher.platformBrightnessTestValue = _theme == 'dark'
        ? Brightness.dark
        : Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(tester);
    await shot(tester, '00_welcome');
    await tester.tap(find.text('Get started'));
    await settle(tester);
    await shot(tester, '01_home');
    await tester.tap(find.text('Add your age'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '35');
    await shot(tester, '01b_age_sheet');
    await tester.tap(find.text('Save'));
    await settle(tester);
    await shot(tester, '01c_home_age_set');
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    for (final (path, name) in [
      ('/routes', '02_routes'),
      ('/run', '04_prerun'),
      ('/recovery', '05_recovery'),
      ('/history', '07_history'),
      ('/zones', '11_zones'),
      ('/settings', '10_settings'),
    ]) {
      router.go(path);
      await shot(tester, name);
    }
  }, skip: !_enabled || !firstRun);

  testWidgets('app screens', (tester) async {
    phone(tester);
    await pumpApp(tester);
    await shot(tester, '01_home');
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    final routeId = await tester.runAsync(
      () async => (await db.select(db.routes).getSingle()).id,
    );
    final runId = await tester.runAsync(
      () async =>
          (await (db.select(db.runs)
                    ..orderBy([(r) => OrderingTerm.desc(r.startedAt)])
                    ..limit(1))
                  .getSingle())
              .id,
    );
    final recId = await tester.runAsync(
      () async => (await db.select(db.recoverySessions).get()).last.id,
    );
    for (final (path, name) in [
      ('/routes', '02_routes'),
      ('/routes/$routeId', '03_route_detail'),
      ('/run', '04_prerun'),
      ('/recovery', '05_recovery'),
      ('/recovery/$recId', '06_recovery_detail'),
      ('/history', '07_history'),
      ('/runs/$runId', '08_summary'),
      ('/settings', '10_settings'),
      ('/zones', '11_zones'),
    ]) {
      router.go(path);
      await shot(tester, name);
      if (name == '08_summary' || name == '05_recovery') {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -1100));
        await shot(tester, '${name}_scrolled');
      }
    }
    router.go('/runs/$runId/share');
    await settle(tester);
    for (final t in ['Midnight', 'Volt', 'Bone', 'Clear']) {
      await tester.tap(find.text(t));
      await shot(tester, '12_share_${t.toLowerCase()}');
    }
  }, skip: !_enabled || firstRun);

  testWidgets('zone change sheet', (tester) async {
    phone(tester);
    await tester.runAsync(_loadFonts);
    final c = RunSessionController(
      location: FakeLocation(),
      recorder: RunRecorder(db),
      settings: SettingsRepository(db),
      voice: FakeVoice(),
      heartRateFactory: (_) => null,
      timerFactory: (_, _) => NoopTimer(),
    );
    c.state.value = const LiveRunState(
      phase: RunPhase.running,
      hasSensor: true,
      targetZone: 2,
      zones: HrZones(187),
    );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Material(
              color: AppTheme.dark().colorScheme.surfaceContainerLow,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: ZoneChangeSheet(controller: c),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/13_zone_sheet.png'),
    );
  }, skip: !_enabled);

  for (final inZone in [false, true]) {
    testWidgets('live run racing a ghost (in zone: $inZone)', (tester) async {
      phone(tester);
      await tester.runAsync(_loadFonts);
      final c = RunSessionController(
        location: FakeLocation(),
        recorder: RunRecorder(db),
        settings: SettingsRepository(db),
        voice: FakeVoice(),
        heartRateFactory: (_) => null,
        timerFactory: (_, _) => NoopTimer(),
      );
      c.state.value = LiveRunState(
        phase: RunPhase.running,
        distanceM: inZone ? 1580 : 1240,
        movingTime: inZone
            ? const Duration(minutes: 8, seconds: 42)
            : const Duration(minutes: 6, seconds: 51),
        currentPace: 328,
        hrBpm: inZone ? 124 : 141,
        hrStale: false,
        hrSource: HrSourceKind.ble,
        hasSensor: true,
        sensor: const SensorState(SensorStatus.connected),
        gps: GpsQuality.good,
        targetZone: 2,
        currentZone: inZone ? 2 : 3,
        zoneStatus: inZone ? ZoneStatus.inZone : ZoneStatus.above,
        zones: const HrZones(187),
        ghost: const GhostLive(
          label: 'Mon 30 Nov',
          gapSeconds: 7,
          gapMetres: 21,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          home: Scaffold(body: LiveRunView(controller: c)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/10_live_run${inZone ? '_in_zone' : ''}.png'),
      );
    }, skip: !_enabled);
  }
}

/// pumpAndSettle with a cap, plus real time for database work.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}
