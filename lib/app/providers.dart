import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../features/ghostlap/data/route_repository.dart';
import '../features/history/data/run_repository.dart';
import '../features/recovery/data/recovery_repository.dart';
import '../features/settings/data/settings_repository.dart';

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
