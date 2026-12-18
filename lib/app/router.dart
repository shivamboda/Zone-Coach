import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'liquid_nav_bar.dart';
import 'providers.dart';

import '../features/dashboard/presentation/home_screen.dart';
import '../features/ghostlap/presentation/route_detail_screen.dart';
import '../features/ghostlap/presentation/routes_screen.dart';
import '../features/history/presentation/history_screen.dart';
import '../features/recovery/presentation/recovery_detail_screen.dart';
import '../features/recovery/presentation/recovery_screen.dart';
import '../features/run_session/application/run_session_controller.dart';
import '../features/run_session/presentation/run_screen.dart';
import '../features/run_session/presentation/run_summary_view.dart';
import '../features/run_session/presentation/sensor_picker_screen.dart';
import '../features/run_session/presentation/share/share_run_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/zone_coach/presentation/zones_screen.dart';

/// App navigation: five bottom tabs, each keeping its own scroll/navigation
/// state (StatefulShellRoute), plus full-screen routes such as Settings.
GoRouter buildRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _TabShell(shell: shell),
      branches: [
        _branch('/home', const HomeScreen()),
        _branch('/routes', const RoutesScreen()),
        _branch('/run', const RunScreen()),
        _branch('/recovery', const RecoveryScreen()),
        _branch('/history', const HistoryScreen()),
      ],
    ),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    GoRoute(
      path: '/recovery/:id',
      builder: (_, state) =>
          RecoveryDetailScreen(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/routes/:id',
      builder: (_, state) =>
          RouteDetailScreen(routeId: state.pathParameters['id']!),
    ),
    GoRoute(path: '/zones', builder: (_, _) => const ZonesScreen()),
    GoRoute(path: '/sensors', builder: (_, _) => const SensorPickerScreen()),
    GoRoute(
      path: '/runs/:id/share',
      builder: (_, state) => ShareRunScreen(runId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/runs/:id',
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: RunSummaryTitle(runId: state.pathParameters['id']!),
          actions: [ShareRunButton(runId: state.pathParameters['id']!)],
        ),
        body: RunSummaryView(
          runId: state.pathParameters['id']!,
          onDone: () => context.pop(),
          onDeleted: () => context.pop(),
        ),
      ),
    ),
  ],
);

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (_, _) => screen)],
);

class _TabShell extends ConsumerWidget {
  const _TabShell({required this.shell});

  final StatefulNavigationShell shell;

  static const _items = [
    NavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
    NavItem(Icons.route_outlined, Icons.route_rounded, 'GhostLap'),
    NavItem(Icons.directions_run_outlined, Icons.directions_run_rounded, 'Run'),
    NavItem(
      Icons.monitor_heart_outlined,
      Icons.monitor_heart_rounded,
      'Recovery',
    ),
    NavItem(Icons.history_outlined, Icons.history_rounded, 'History'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(runSessionProvider);
    final inset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      // Pages end at the bar's top edge; only the bubble rises over them.
      extendBody: true,
      body: Padding(
        padding: EdgeInsets.only(bottom: LiquidNavBar.barHeight + inset),
        child: MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          child: shell,
        ),
      ),
      bottomNavigationBar: ValueListenableBuilder(
        valueListenable: run.state,
        builder: (context, s, _) => LiquidNavBar(
          items: _items,
          selectedIndex: shell.currentIndex,
          onSelected: (i) =>
              shell.goBranch(i, initialLocation: i == shell.currentIndex),
          liveIndex: 2,
          // From the start of a run until Done or Delete.
          immersed:
              s.phase == RunPhase.running ||
              s.phase == RunPhase.paused ||
              s.phase == RunPhase.finished,
          // Pulse speed in steps of 5 bpm, so it doesn't restart every
          // second.
          live: s.isActive
              ? LiveBeat(
                  bpm: s.hrBpm == null || s.hrStale
                      ? null
                      : (s.hrBpm! / 5).round() * 5,
                  paused: s.phase == RunPhase.paused,
                )
              : null,
        ),
      ),
    );
  }
}
