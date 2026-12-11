import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/dashboard/presentation/home_screen.dart';
import '../features/ghostlap/presentation/route_detail_screen.dart';
import '../features/ghostlap/presentation/routes_screen.dart';
import '../features/history/presentation/history_screen.dart';
import '../features/recovery/presentation/recovery_detail_screen.dart';
import '../features/recovery/presentation/recovery_screen.dart';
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

class _TabShell extends StatelessWidget {
  const _TabShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: 'GhostLap',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_run_outlined),
            selectedIcon: Icon(Icons.directions_run),
            label: 'Run',
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            selectedIcon: Icon(Icons.monitor_heart),
            label: 'Recovery',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
        ],
      ),
    );
  }
}
