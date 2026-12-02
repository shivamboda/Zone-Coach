import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import 'route_shape.dart';
import 'routes_screen.dart' show routeShapeProvider;

final _attemptsProvider = StreamProvider.autoDispose.family<List<Run>, String>(
  (ref, id) => ref.watch(routeRepositoryProvider).watchAttempts(id),
);

class RouteDetailScreen extends ConsumerWidget {
  const RouteDetailScreen({required this.routeId, super.key});
  final String routeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final route = ref
        .watch(routesProvider)
        .value
        ?.where((r) => r.route.id == routeId)
        .firstOrNull
        ?.route;
    final attempts = ref.watch(_attemptsProvider(routeId)).value ?? const [];
    final shape = ref.watch(routeShapeProvider(routeId)).value;

    return Scaffold(
      appBar: AppBar(
        title: Text(route?.name ?? 'Route'),
        actions: [
          if (route != null)
            IconButton(
              tooltip: 'Rename',
              icon: const Icon(Icons.edit_rounded),
              onPressed: () => _rename(context, ref, route),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Container(
            height: 220,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: shape == null
                ? null
                : RouteShape(path: shape, strokeWidth: 4),
          ),
          const SizedBox(height: AppSpacing.md),
          if (attempts.isNotEmpty)
            FilledButton.icon(
              onPressed: () => _race(context, ref, attempts.first),
              icon: const Icon(Icons.bolt_rounded),
              label: const Text('Race your best'),
            ),
          if (attempts.length >= 2) ...[
            const SizedBox(height: AppSpacing.md),
            SectionCard(
              title: 'Progress',
              child: _ProgressChart(attempts: attempts),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Attempts', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tap a run to race it next time',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < attempts.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: i == 0
                      ? AppColors.volt
                      : theme.colorScheme.surfaceContainerHigh,
                  foregroundColor: i == 0
                      ? AppColors.onVolt
                      : theme.colorScheme.onSurface,
                  child: Text('${i + 1}'),
                ),
                title: Text(
                  '${Fmt.pace(_paceOf(attempts[i]))} /km',
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  '${Fmt.shortDate(attempts[i].startedAt)} · '
                  '${Fmt.km(attempts[i].distanceM)} km · '
                  '${Fmt.duration(attempts[i].movingTimeMs)}'
                  '${attempts[i].avgHr == null ? '' : ' · ${attempts[i].avgHr} bpm'}',
                ),
                trailing: i == 0
                    ? StatusBadge(label: 'PB', color: theme.colorScheme.primary)
                    : null,
                onTap: () => _race(context, ref, attempts[i]),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _race(BuildContext context, WidgetRef ref, Run run) async {
    await ref.read(settingsRepositoryProvider).setGhostNextRun(run.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Next run races your ${Fmt.shortDate(run.startedAt)} ghost.',
        ),
      ),
    );
    context.go('/run');
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, RunRoute r) async {
    final c = TextEditingController(text: r.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename route'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(hintText: 'e.g. Park loop'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    c.dispose();
    if (name == null || name.isEmpty) return;
    await ref.read(routeRepositoryProvider).rename(r.id, name);
  }
}

double _paceOf(Run r) => r.movingTimeMs / r.distanceM;

/// Average pace per attempt, oldest → newest. Lower is faster; the best
/// run is a volt dot.
class _ProgressChart extends StatelessWidget {
  const _ProgressChart({required this.attempts});
  final List<Run> attempts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byDate = [...attempts]
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final mins = [for (final r in byDate) _paceOf(r) / 60];
    final best = mins.reduce((a, b) => a < b ? a : b);
    final lo = mins.reduce((a, b) => a < b ? a : b);
    final hi = mins.reduce((a, b) => a > b ? a : b);
    final pad = ((hi - lo) * 0.25).clamp(0.25, 5.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 150,
          child: LineChart(
            LineChartData(
              minY: lo - pad,
              maxY: hi + pad,
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < mins.length; i++)
                      FlSpot(i.toDouble(), mins[i]),
                  ],
                  color: theme.colorScheme.primary,
                  barWidth: 3,
                  isCurved: true,
                  preventCurveOverShooting: true,
                  dotData: FlDotData(
                    getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                      radius: spot.y == best ? 6 : 4,
                      color: spot.y == best
                          ? AppColors.volt
                          : theme.colorScheme.primary,
                      strokeWidth: spot.y == best ? 2 : 0,
                      strokeColor: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              lineTouchData: const LineTouchData(enabled: false),
              titlesData: const FlTitlesData(
                topTitles: AxisTitles(),
                rightTitles: AxisTitles(),
                bottomTitles: AxisTitles(),
                leftTitles: AxisTitles(),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Pace · lower is faster',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
