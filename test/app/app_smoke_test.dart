import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zone_coach/app/app.dart';
import 'package:zone_coach/app/providers.dart';
import 'package:zone_coach/core/database/app_database.dart';
import 'package:zone_coach/features/run_session/application/run_session_controller.dart';
import 'package:zone_coach/features/run_session/data/run_recorder.dart';
import 'package:zone_coach/features/settings/data/settings_repository.dart';

import '../features/run_session/run_session_controller_test.dart'
    show FakeLocation, NoopTimer;
import '../features/run_session/spoken_and_queue_test.dart' show FakeVoice;
import '../support/test_database.dart';

void main() {
  late AppDatabase db;
  late FakeLocation location;

  setUp(() {
    db = newTestDatabase();
    location = FakeLocation();
  });
  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester, {bool welcomed = true}) async {
    if (welcomed) await SettingsRepository(db).setWelcomeSeen();
    final voice = FakeVoice();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 26)),
          locationSourceProvider.overrideWithValue(location),
          voiceOutputProvider.overrideWithValue(voice),
          runSessionProvider.overrideWith(
            (ref) => RunSessionController(
              location: location,
              recorder: RunRecorder(db),
              settings: SettingsRepository(db),
              voice: voice,
              heartRateFactory: (_) => null,
              clock: () => DateTime(2026, 11, 26, 7),
              timerFactory: (_, _) => NoopTimer(),
            ),
          ),
        ],
        child: const ZoneCoachApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('starts on Home with an honest empty week', (tester) async {
    await pumpApp(tester);
    expect(find.text('THIS WEEK'), findsOneWidget);
    // Running and machines, both honestly zero.
    expect(find.text('0.00 km', findRichText: true), findsNWidgets(2));
    expect(find.text('--:-- /km', findRichText: true), findsOneWidget);
  });

  testWidgets('Start a run stays pinned above the tab bar', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 914); // Pixel 7a
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    final start = find.ancestor(
      of: find.text('Start a run'),
      matching: find.byType(InkWell),
    );
    final before = tester.getRect(start);
    final bubble = tester.getRect(find.byKey(const ValueKey('nav_bubble')));
    expect(before.bottom, lessThanOrEqualTo(bubble.top));
    expect(before.top, greaterThan(914 * 0.7), reason: 'in thumb reach');

    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getRect(start), before);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('START'), findsOneWidget);
  });

  group('Welcome screen', () {
    testWidgets('a fresh install sees it once', (tester) async {
      await pumpApp(tester, welcomed: false);
      expect(
        find.text('Your heart-rate coach, in your earbuds.'),
        findsOneWidget,
      );
      expect(find.text('THIS WEEK'), findsNothing);

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(find.text('THIS WEEK'), findsOneWidget);
      expect(find.text('GET SET UP'), findsOneWidget);
      expect(await SettingsRepository(db).getWelcomeSeen(), isTrue);
    });

    testWidgets('people updating with runs skip it', (tester) async {
      await insertRun(db, startedAt: DateTime(2026, 11, 20));
      await pumpApp(tester, welcomed: false);
      expect(find.text('Get started'), findsNothing);
      expect(find.text('THIS WEEK'), findsOneWidget);
    });
  });

  group('Delete all data', () {
    // Database transactions need real (not simulated) time to finish.
    Future<void> realTime(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> openDelete(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('tab_Home')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Delete all data'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete all data'));
      await tester.pumpAndSettle();
    }

    RunSessionController session(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(ZoneCoachApp)))
            .read(runSessionProvider);

    testWidgets('is refused while recording, and nothing is lost', (
      tester,
    ) async {
      // The Run tab pulses while recording; with motion off it holds still
      // so the screen can settle.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpApp(tester);
      await session(tester).start();
      await tester.pump();
      await openDelete(tester);
      expect(find.text('You\'re recording'), findsOneWidget);
      expect(find.text('Delete all data?'), findsNothing);
      expect(await db.select(db.runs).get(), hasLength(1));
    });

    testWidgets('closes a finished run left open on the Run tab', (
      tester,
    ) async {
      await pumpApp(tester);
      final c = session(tester);
      await c.start();
      unawaited(c.stop());
      await realTime(tester);
      expect(c.state.value.phase, RunPhase.finished);
      await openDelete(tester);
      await tester.tap(find.text('Delete'));
      await realTime(tester);
      expect(c.state.value.phase, RunPhase.idle);
      expect(await db.select(db.runs).get(), isEmpty);
    });
  });

  group('Get set up card', () {
    testWidgets('a new user sees three steps, none done', (tester) async {
      await pumpApp(tester);
      expect(find.text('GET SET UP'), findsOneWidget);
      expect(find.text('0 of 3'), findsOneWidget);
      expect(find.text('Connect your tracker'), findsOneWidget);
      expect(find.text('Add your age'), findsOneWidget);
      expect(find.text('Go for your first run'), findsOneWidget);
    });

    testWidgets('steps tick off as they are done', (tester) async {
      await pumpApp(tester);
      final s = SettingsRepository(db);
      await s.setSensor(const SavedSensor(id: 'a', name: 'WHOOP'));
      await s.setAge(35);
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget);
      // Done steps show what was set instead of the hint.
      expect(find.text('Watch, band or chest strap'), findsNothing);
      expect(find.text('WHOOP'), findsOneWidget);
      expect(find.text('Age 35'), findsOneWidget);
      expect(find.text('Zone Coach talks you through it'), findsOneWidget);
    });

    testWidgets('gone once everything is done', (tester) async {
      final s = SettingsRepository(db);
      await s.setSensor(const SavedSensor(id: 'a', name: 'WHOOP'));
      await s.setAge(35);
      await insertRun(db, startedAt: DateTime(2026, 11, 20));
      await pumpApp(tester);
      expect(find.text('GET SET UP'), findsNothing);
    });

    testWidgets('closing it hides it for good', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Hide setup'));
      await tester.pumpAndSettle();
      expect(find.text('GET SET UP'), findsNothing);
      expect(await SettingsRepository(db).getSetupHidden(), isTrue);
    });

    testWidgets('age is asked right on Home', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Add your age'));
      await tester.pumpAndSettle();
      expect(find.text('How old are you?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an age between 10 and 100'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '35');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('How old are you?'), findsNothing);
      expect(find.text('1 of 3'), findsOneWidget);
      expect(find.text('Age 35'), findsOneWidget);
      expect((await SettingsRepository(db).getZoneSettings()).age, 35);
    });
  });

  testWidgets('every tab opens and shows its empty state', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('tab_GhostLap')));
    await tester.pumpAndSettle();
    expect(find.text('No routes yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab_Run')));
    await tester.pumpAndSettle();
    expect(find.text('START'), findsOneWidget);
    expect(find.text('No heart-rate sensor'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab_Recovery')));
    await tester.pumpAndSettle();
    expect(
      find.text('Finish a Z3+ run, then stand still 2 min'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('tab_History')));
    await tester.pumpAndSettle();
    expect(find.text('No runs yet'), findsOneWidget);
  });

  testWidgets('a recorded run shows in weekly totals and history', (
    tester,
  ) async {
    await insertRun(db, startedAt: DateTime(2026, 11, 24, 7));
    await pumpApp(tester);
    expect(find.text('5.00 km', findRichText: true), findsWidgets);
    expect(find.text('5:00 /km', findRichText: true), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab_History')));
    await tester.pumpAndSettle();
    expect(find.text('5.00 km'), findsWidgets);
  });

  testWidgets('starting a run shows the live screen; finishing saves it', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab_Run')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('START'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Hold to finish'), findsOneWidget);
    expect(find.text('Searching for GPS'), findsOneWidget);
    expect(find.text('No sensor'), findsOneWidget);

    // A tap must NOT finish the run (pocket protection)...
    await tester.tap(find.text('Hold to finish'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Hold to finish'), findsOneWidget);
    // ...holding for 1.2 s does.
    final hold = await tester.startGesture(
      tester.getCenter(find.text('Hold to finish')),
    );
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    // Database transactions need real (not simulated) time to finish.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Run saved'), findsOneWidget);
    expect((await db.select(db.runs).getSingle()).status, RunStatus.completed);
  });

  testWidgets('an interrupted run is offered for saving', (tester) async {
    await insertRun(
      db,
      startedAt: DateTime(2026, 11, 25, 7),
      status: RunStatus.recording,
    );
    await pumpApp(tester);
    expect(find.text('UNFINISHED RUN'), findsOneWidget);
    await tester.tap(find.text('Save run'));
    await tester.pumpAndSettle();
    expect(find.text('UNFINISHED RUN'), findsNothing);
    expect((await db.select(db.runs).getSingle()).status, RunStatus.completed);
  });

  testWidgets('GhostLap help text follows the interval and ghost settings', (
    tester,
  ) async {
    final settings = SettingsRepository(db);
    await settings.setGhostInterval(250);
    await settings.setGhostRaceBest(false);
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab_GhostLap')));
    await tester.pumpAndSettle();
    expect(find.textContaining('every 250 m'), findsOneWidget);
    expect(find.textContaining('your last run'), findsOneWidget);

    await settings.setGhostInterval(1000);
    await tester.pumpAndSettle();
    expect(find.textContaining('every 1 km'), findsOneWidget);
  });

  testWidgets('Settings switches theme and persists it', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Appearance'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark').last);
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
