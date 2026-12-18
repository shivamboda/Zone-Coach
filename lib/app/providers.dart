import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../features/ghostlap/data/route_repository.dart';
import '../features/history/data/export_service.dart';
import '../features/history/data/run_repository.dart';
import '../features/recovery/data/recovery_repository.dart';
import '../features/run_session/application/run_session_controller.dart';
import '../features/run_session/data/run_recorder.dart';
import '../features/settings/data/settings_repository.dart';
import '../sensors/audio/announcement_queue.dart';
import '../sensors/audio/natural_voice_output.dart';
import '../sensors/heart_rate/ble/ble_heart_rate_provider.dart';
import '../sensors/heart_rate/ble/ble_scanner.dart';
import '../sensors/heart_rate/simulated_heart_rate_provider.dart';
import '../sensors/location/location_source.dart';

/// Dependency injection lives here.
///
/// The database is provided by `main()` (real, on-disk) or by tests
/// (in-memory) via `ProviderScope(overrides: [...])`. Everything else is
/// derived from it, so swapping one override swaps the whole data layer.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

final runRepositoryProvider = Provider(
  (ref) => RunRepository(ref.watch(databaseProvider)),
);
final recoveryRepositoryProvider = Provider(
  (ref) => RecoveryRepository(ref.watch(databaseProvider)),
);
final routeRepositoryProvider = Provider(
  (ref) => RouteRepository(ref.watch(databaseProvider)),
);
final settingsRepositoryProvider = Provider(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

/// Injectable clock so time-dependent code (weekly totals) is testable.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final themeModeProvider = StreamProvider<ThemeMode>(
  (ref) => ref.watch(settingsRepositoryProvider).watchThemeMode(),
);

final recentRunsProvider = StreamProvider(
  (ref) => ref.watch(runRepositoryProvider).watchCompletedRuns(limit: 3),
);
final allRunsProvider = StreamProvider(
  (ref) => ref.watch(runRepositoryProvider).watchCompletedRuns(),
);
final weeklySummaryProvider = StreamProvider(
  (ref) => ref
      .watch(runRepositoryProvider)
      .watchWeeklySummary(ref.watch(clockProvider)()),
);
final recoverySessionsProvider = StreamProvider(
  (ref) => ref.watch(recoveryRepositoryProvider).watchSessions(),
);
final routesProvider = StreamProvider(
  (ref) => ref.watch(routeRepositoryProvider).watchRoutes(),
);

// ---------------------------------------------------------------- devices
// Each device integration is behind an interface; tests override these.

final locationSourceProvider = Provider<LocationSource>(
  (ref) => GeolocatorLocationSource(),
);

/// Natural pre-recorded voice, with the phone's TTS as automatic backup.
/// Everything a run says goes through this.
final voiceOutputProvider = Provider<VoiceOutput>(
  (ref) => NaturalVoiceOutput(),
);
final bleScannerProvider = Provider((ref) => BleScanner());

/// Builds the live heart-rate source for the sensor the user picked.
/// The simulated sensor only exists in debug builds.
final heartRateFactoryProvider = Provider<HeartRateFactory>(
  (ref) => (sensor) {
    if (sensor == null) return null;
    if (sensor.isSimulated) {
      return kDebugMode ? SimulatedHeartRateProvider() : null;
    }
    return BleHeartRateProvider(deviceId: sensor.id, deviceName: sensor.name);
  },
);

// ------------------------------------------------------------ run session

final exportServiceProvider = Provider(
  (ref) => ExportService(ref.watch(databaseProvider)),
);

final runRecorderProvider = Provider(
  (ref) => RunRecorder(ref.watch(databaseProvider), deleteCueLogs: true),
);

/// One controller for the app's lifetime, so a run survives navigating
/// between tabs.
final runSessionProvider = Provider<RunSessionController>((ref) {
  final c = RunSessionController(
    location: ref.watch(locationSourceProvider),
    recorder: ref.watch(runRecorderProvider),
    settings: ref.watch(settingsRepositoryProvider),
    voice: ref.watch(voiceOutputProvider),
    heartRateFactory: ref.watch(heartRateFactoryProvider),
    routes: ref.watch(routeRepositoryProvider),
    clock: ref.watch(clockProvider),
    keepCueLog: true,
  );
  ref.onDispose(c.dispose);
  return c;
});

final welcomeSeenProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchWelcomeSeen(),
);
final setupHiddenProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchSetupHidden(),
);
final savedSensorProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchSensor(),
);
final ghostSettingsProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchGhostSettings(),
);
final zoneSettingsProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchZoneSettings(),
);
final autoPauseProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchAutoPause(),
);
final recoveryAfterRunProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchRecoveryAfterRun(),
);

/// Outdoor (false) or indoor (true), remembered between sessions.
final indoorProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchIndoor(),
);

/// Which indoor machine, remembered between sessions.
final machineProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchMachine(),
);

final voiceEnabledProvider = StreamProvider(
  (ref) => ref.watch(settingsRepositoryProvider).watchVoiceEnabled(),
);

/// A run interrupted by a crash or a killed app, waiting for the user to
/// save or discard it. Invalidate after acting on it.
final unfinishedRunProvider = FutureProvider<Run?>((ref) {
  final active = ref.watch(runSessionProvider).state.value;
  return ref
      .watch(runRecorderProvider)
      .findUnfinished(excludingId: active.isActive ? active.runId : null);
});

final runDetailsProvider = FutureProvider.family<RunDetails?, String>(
  (ref, id) => ref.watch(runRecorderProvider).loadDetails(id),
);
