import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/activity.dart';
import '../../../core/utils/formatters.dart';
import '../../zone_coach/domain/hr_zones.dart';
import '../domain/recovery_test.dart';
import 'recovery_check_card.dart';

/// Recovery chart series colours, from the theme's palette.
Color oneMinColor(BuildContext context) => AppPalette.of(context).data;
Color twoMinColor(BuildContext context) => AppPalette.of(context).twoMin;

/// Checks needed in one zone before a trend is drawn.
const _trendMin = 3;

/// One screen: the latest check after a run, how it compares with the
/// runner's usual from the same zone, the trend for that zone, and every
/// check. Tests from the old mid-run button sit apart, not counted.
class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(recoverySessionsProvider);
    final zones = ref.watch(zoneSettingsProvider).value?.zones;
    final runs = {
      for (final r in ref.watch(allRunsProvider).value ?? const <Run>[])
        r.id: r,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Recovery')),
      body: sessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (all) {
          final checks = all
              .where((s) => s.mode == RecoveryMode.afterRun)
              .toList();
          final earlier = all
              .where((s) => s.mode != RecoveryMode.afterRun)
              .toList();
          if (all.isEmpty) return const _Empty();
          final latest = checks.where(isCounted).firstOrNull;
          final zone = latest == null ? 0 : startZoneOf(latest, zones);
          final inZone = latest == null
              ? const <RecoverySession>[]
              : [latest, ...comparableBefore(latest, all, zones)];
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              if (latest != null)
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  onTap: () => context.push('/recovery/${latest.id}'),
                  child: RecoveryCheckCard(
                    session: latest,
                    zone: zone,
                    usual: usualDrop(comparableBefore(latest, all, zones)),
                    title:
                        'LATEST · ${Fmt.shortDate(latest.startedAt).toUpperCase()}',
                  ),
                )
              else
                const _NoChecksYet(),
              if (latest != null) ...[
                const SizedBox(height: AppSpacing.md),
                SectionCard(
                  title:
                      '${zone > 0 ? 'Zone $zone' : 'Your'} '
                      '${latest.walked == true ? 'walking ' : ''}trend',
                  child: inZone.length < _trendMin
                      ? Text(
                          '${_trendMin - inZone.length} more '
                          '${zone > 0 ? 'zone $zone ' : ''}'
                          'check${_trendMin - inZone.length == 1 ? '' : 's'} '
                          'for a trend. Only checks that start in the same '
                          'zone are compared.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        )
                      : _TrendDots(sessions: inZone.reversed.toList()),
                ),
              ],
              if (checks.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Past checks',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final s in checks)
                  _CheckTile(
                    session: s,
                    zone: startZoneOf(s, zones),
                    run: runs[s.runId],
                    tag: s.walked == true ? 'walked' : null,
                  ),
              ],
              if (earlier.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _Earlier(sessions: earlier, zones: zones, runs: runs),
              ],
              const SizedBox(height: AppSpacing.md),
              const _Disclaimer(),
            ],
          );
        },
      ),
    );
  }
}

/// 1-minute drops in one zone over time: dots, plus the runner's usual.
class _TrendDots extends StatelessWidget {
  const _TrendDots({required this.sessions});

  /// Oldest first, all in the same zone, all counted.
  final List<RecoverySession> sessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final recent = sessions.length > 20
        ? sessions.sublist(sessions.length - 20)
        : sessions;
    final first = recent.first.startedAt;
    double x(RecoverySession s) => s.startedAt.difference(first).inHours / 24;
    final drops = [for (final s in recent) dropAt(s, s.hr60).toDouble()];
    final usual = usualDrop(recent.reversed.toList())!.toDouble();
    final lo = [...drops, usual].reduce((a, b) => a < b ? a : b);
    final hi = [...drops, usual].reduce((a, b) => a > b ? a : b);
    final step = hi - lo > 30 ? 10.0 : 5.0;
    final minY = (lo / step).floor() * step - step;
    final maxY = (hi / step).ceil() * step + step;
    final maxX = x(recent.last);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 160,
          child: LineChart(
            LineChartData(
              minY: minY,
              maxY: maxY,
              minX: -0.5,
              maxX: maxX + 0.5,
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < recent.length; i++)
                      FlSpot(x(recent[i]), drops[i]),
                  ],
                  barWidth: 0,
                  color: Colors.transparent,
                  dotData: FlDotData(
                    getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                      radius: 5,
                      color: oneMinColor(context),
                      strokeWidth: 2,
                      strokeColor: theme.colorScheme.surface,
                    ),
                  ),
                ),
              ],
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: usual,
                    color: muted,
                    strokeWidth: 1.5,
                    dashArray: [6, 4],
                  ),
                ],
              ),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: theme.colorScheme.outline.withValues(alpha: 0.4),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              lineTouchData: const LineTouchData(enabled: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                bottomTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    interval: step,
                    getTitlesWidget: (v, meta) => v == meta.min || v == meta.max
                        ? const SizedBox.shrink()
                        : Text(
                            formatDrop(v.round()),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '1-minute drop per check · dashed line: your usual '
          '(${formatDrop(usual.round())}) · higher is better',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}

class _CheckTile extends StatelessWidget {
  const _CheckTile({
    required this.session,
    required this.zone,
    this.run,
    this.tag,
  });
  final RecoverySession session;
  final int zone;
  final Run? run;

  /// "Standing" or "Walking" for tests from the old mid-run button.
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final s = session;
    final counted = isCounted(s);
    final r = run;
    final what = r == null
        ? null
        : r.isRunning && r.distanceM > 0
        ? '${Fmt.km(r.distanceM)} km ${r.noun}'
        : r.indoorMachine?.label.toLowerCase() ?? r.noun;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: () => context.push('/recovery/${s.id}'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        counted
                            ? '${formatDrop(dropAt(s, s.hr60))} in 1 min · '
                                  '${formatDrop(dropAt(s, s.hr120))} in 2'
                            : 'Not counted',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: counted ? null : muted,
                        ),
                      ),
                      Text(
                        [
                          Fmt.shortDate(s.startedAt),
                          ?what,
                          if (zone > 0) 'zone $zone',
                          ?tag,
                        ].join(' · '),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tests from the old mid-run button: kept, but measured differently, so
/// not counted in the usual or the trend.
class _Earlier extends StatelessWidget {
  const _Earlier({
    required this.sessions,
    required this.zones,
    required this.runs,
  });
  final List<RecoverySession> sessions;
  final HrZones? zones;
  final Map<String, Run> runs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          'Earlier tests (${sessions.length})',
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Text(
          'Taken during runs, standing or walking. Measured differently, '
          'so not compared with checks.',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          0,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        children: [
          for (final s in sessions)
            _CheckTile(
              session: s,
              zone: startZoneOf(s, zones),
              run: runs[s.runId],
              tag: s.mode == RecoveryMode.passive ? 'standing' : 'walking',
            ),
        ],
      ),
    );
  }
}

class _NoChecksYet extends StatelessWidget {
  const _NoChecksYet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'No checks yet',
      child: Text(
        'Finish a run with your heart rate in zone 3 or above. The app times '
        'two minutes of standing still, then tells you how far your heart '
        'rate dropped.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const GuideEmptyState(
    icon: Icons.monitor_heart_rounded,
    title: 'No recovery checks yet',
    steps: [
      'Finish a run with your heart rate in zone 3 or above.',
      'Stand still for two minutes. The app times it for you.',
      "You'll hear how far your heart rate dropped. Over the weeks, bigger "
          'drops from the same zone usually mean better fitness.',
    ],
    footnote: 'A training indicator, not a medical measurement.',
  );
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      'Bigger drops mean better recovery. Compare with your own checks, '
      "not other people's. A training indicator, not a medical measurement.",
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
