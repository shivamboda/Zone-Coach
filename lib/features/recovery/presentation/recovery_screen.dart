import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/fun_components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../history/data/run_repository.dart';
import '../domain/recovery_test.dart';

/// Colours for the two recovery measures, used consistently everywhere.
/// Recovery chart series colours, from the theme's palette.
Color oneMinColor(BuildContext context) => AppPalette.of(context).data;
Color twoMinColor(BuildContext context) => AppPalette.of(context).twoMin;

class RecoveryScreen extends ConsumerStatefulWidget {
  const RecoveryScreen({super.key});

  @override
  ConsumerState<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends ConsumerState<RecoveryScreen> {
  /// Null until the user picks a tab: then the type of the latest test.
  RecoveryMode? _picked;

  /// Starting zone to compare (0 = all). Null: the latest test's zone.
  int? _pickedZone;

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(recoverySessionsProvider);
    final now = ref.watch(clockProvider)();
    final zones = ref.watch(zoneSettingsProvider).value?.zones;
    // Older tests didn't store their zone: work it out from today's zones.
    int zoneOf(RecoverySession s) =>
        s.startZone ?? zones?.zoneOf(s.startHr) ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Recovery')),
      body: sessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (all) {
          if (all.isEmpty) return const _Empty();
          final mode = _picked ?? all.first.mode;
          final ofMode = all.where((s) => s.mode == mode).toList();
          final completeAll = ofMode
              .where((s) => s.status == RecoveryStatus.complete)
              .toList();
          final zonesTested = {
            for (final s in completeAll) zoneOf(s),
          }.where((z) => z > 0).toList()..sort();
          var zone =
              _pickedZone ??
              (completeAll.isEmpty ? 0 : zoneOf(completeAll.first));
          if (zone != 0 && !zonesTested.contains(zone)) zone = 0;
          // Like with like: a drop from zone 5 isn't comparable with one
          // from zone 3.
          final complete = zone == 0
              ? completeAll
              : completeAll.where((s) => zoneOf(s) == zone).toList();
          final bestIds = {
            for (final z in zonesTested)
              _best(completeAll.where((s) => zoneOf(s) == z))?.id,
          };
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              SegmentedButton<RecoveryMode>(
                segments: const [
                  ButtonSegment(
                    value: RecoveryMode.passive,
                    label: Text('Passive'),
                    icon: Icon(Icons.accessibility_new_rounded),
                  ),
                  ButtonSegment(
                    value: RecoveryMode.active,
                    label: Text('Active'),
                    icon: Icon(Icons.directions_walk_rounded),
                  ),
                  ButtonSegment(
                    value: RecoveryMode.afterRun,
                    label: Text('After run'),
                    icon: Icon(Icons.flag_rounded),
                  ),
                ],
                showSelectedIcon: false,
                selected: {mode},
                onSelectionChanged: (s) => setState(() {
                  _picked = s.first;
                  _pickedZone = null;
                }),
              ),
              if (zonesTested.length > 1) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final z in [...zonesTested, 0])
                      ChoiceChip(
                        label: Text(z == 0 ? 'All' : 'Zone $z'),
                        showCheckmark: false,
                        selected: z == zone,
                        onSelected: (_) => setState(() => _pickedZone = z),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              if (complete.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    mode == RecoveryMode.afterRun
                        ? 'No checks yet. One runs by itself when you finish '
                              'a run in zone 3 or above.'
                        : 'No complete ${mode.name} tests yet.',
                    textAlign: TextAlign.center,
                  ),
                )
              else ...[
                _Latest(
                  session: complete.first,
                  all: complete,
                  zone: zoneOf(complete.first),
                ),
                const SizedBox(height: AppSpacing.md),
                _Bests(complete: complete),
                if (complete.length >= 2) ...[
                  const SizedBox(height: AppSpacing.md),
                  SectionCard(
                    title: 'Trend',
                    child: _TrendChart(sessions: complete.reversed.toList()),
                  ),
                ],
                // Averages only say something once there are two tests.
                if (complete.length >= 2) ...[
                  const SizedBox(height: AppSpacing.md),
                  _Periods(complete: complete, now: now),
                ],
              ],
              const SizedBox(height: AppSpacing.lg),
              Text('All tests', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              for (final s in ofMode)
                _SessionTile(
                  session: s,
                  zone: zoneOf(s),
                  isBest: bestIds.contains(s.id),
                ),
              const SizedBox(height: AppSpacing.md),
              const _Disclaimer(),
            ],
          );
        },
      ),
    );
  }
}

int _drop(RecoverySession s, int? later) => s.startHr - later!;

/// Biggest 1-minute drop, or null.
RecoverySession? _best(Iterable<RecoverySession> l) => l.isEmpty
    ? null
    : l.reduce((a, b) => _drop(b, b.hr60) > _drop(a, a.hr60) ? b : a);

class _Latest extends StatelessWidget {
  const _Latest({required this.session, required this.all, required this.zone});
  final RecoverySession session;
  final List<RecoverySession> all;
  final int zone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final d60 = _drop(session, session.hr60);
    final d120 = _drop(session, session.hr120);
    final avg60 = all.length < 2
        ? null
        : all.skip(1).map((s) => _drop(s, s.hr60)).reduce((a, b) => a + b) /
              (all.length - 1);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LATEST · ${Fmt.shortDate(session.startedAt).toUpperCase()}',
            style: theme.textTheme.labelMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _BigDrop(
                  label: '1 MIN',
                  value: d60,
                  startHr: session.startHr,
                  color: oneMinColor(context),
                ),
              ),
              Expanded(
                child: _BigDrop(
                  label: '2 MIN',
                  value: d120,
                  startHr: session.startHr,
                  color: twoMinColor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'From ${session.startHr} bpm'
            '${zone > 0 ? ' (zone $zone)' : ''}'
            '${avg60 == null ? '' : ' · ${_vsAverage(d60, avg60)}'}',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  static String _vsAverage(int d, double avg) {
    final diff = d - avg;
    if (diff.abs() < 1) return 'same as your average';
    return diff > 0
        ? '${diff.round()} bpm better than your average'
        : '${(-diff).round()} bpm below your average';
  }
}

class _BigDrop extends StatelessWidget {
  const _BigDrop({
    required this.label,
    required this.value,
    required this.startHr,
    required this.color,
  });
  final String label;
  final int value;
  final int startHr;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: theme.textTheme.labelMedium),
          ],
        ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: formatDrop(value),
                style: theme.textTheme.displayMedium,
              ),
              TextSpan(
                text: ' bpm',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Text(
          '${dropPercent(startHr, value)}% of start',
          style: theme.textTheme.titleSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _Bests extends StatelessWidget {
  const _Bests({required this.complete});
  final List<RecoverySession> complete;

  @override
  Widget build(BuildContext context) {
    final st = RecoveryStats.of([
      for (final s in complete) (_drop(s, s.hr60), _drop(s, s.hr120)),
    ]);
    return Row(
      children: [
        Expanded(
          child: _PbCard(label: 'Best 1 min', value: st.best60!),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _PbCard(label: 'Best 2 min', value: st.best120!),
        ),
      ],
    );
  }
}

class _PbCard extends StatelessWidget {
  const _PbCard({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          const IconTile(icon: Icons.emoji_events_rounded),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: StatTile(
                label: label,
                value: formatDrop(value),
                unit: 'bpm',
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.sessions});

  /// Oldest first.
  final List<RecoverySession> sessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recent = sessions.length > 20
        ? sessions.sublist(sessions.length - 20)
        : sessions;
    LineChartBarData line(int? Function(RecoverySession) pick, Color c) =>
        LineChartBarData(
          spots: [
            for (var i = 0; i < recent.length; i++)
              FlSpot(
                i.toDouble(),
                _drop(recent[i], pick(recent[i])).toDouble(),
              ),
          ],
          color: c,
          barWidth: 3,
          isCurved: true,
          preventCurveOverShooting: true,
          dotData: const FlDotData(show: true),
        );
    // Round the axis to whole steps so labels never collide.
    final values = [
      for (final s in recent) ...[
        _drop(s, s.hr60).toDouble(),
        _drop(s, s.hr120).toDouble(),
      ],
    ];
    final lo = values.reduce((a, b) => a < b ? a : b);
    final hi = values.reduce((a, b) => a > b ? a : b);
    final step = hi - lo > 30 ? 10.0 : 5.0;
    final minY = (lo / step).floor() * step;
    final maxY = (hi / step).ceil() * step;
    return Column(
      children: [
        SizedBox(
          height: 180,
          child: LineChart(
            LineChartData(
              minY: minY,
              maxY: maxY == minY ? minY + step : maxY,
              lineBarsData: [
                line((s) => s.hr60, oneMinColor(context)),
                line((s) => s.hr120, twoMinColor(context)),
              ],
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: theme.colorScheme.outline.withValues(alpha: 0.5),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                bottomTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 32,
                    interval: step,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Drop in bpm · higher is better',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Periods extends StatelessWidget {
  const _Periods({required this.complete, required this.now});
  final List<RecoverySession> complete;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final weekStart = RunRepository.startOfWeek(now);
    final monthStart = DateTime(now.year, now.month);
    String avg(
      Iterable<RecoverySession> list,
      int? Function(RecoverySession) f,
    ) {
      final l = list.toList();
      if (l.isEmpty) return '—';
      return formatDrop(
        (l.map((s) => _drop(s, f(s))).reduce((a, b) => a + b) / l.length)
            .round(),
      );
    }

    final week = complete.where((s) => !s.startedAt.isBefore(weekStart));
    final month = complete.where((s) => !s.startedAt.isBefore(monthStart));
    final theme = Theme.of(context);
    TableRow row(String label, Iterable<RecoverySession> l) => TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Text(label, style: theme.textTheme.bodyLarge),
        ),
        Text('${l.length}', textAlign: TextAlign.end),
        Text(avg(l, (s) => s.hr60), textAlign: TextAlign.end),
        Text(avg(l, (s) => s.hr120), textAlign: TextAlign.end),
      ],
    );
    final head = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return SectionCard(
      title: 'Averages',
      child: Table(
        columnWidths: const {0: FlexColumnWidth(2)},
        children: [
          TableRow(
            children: [
              const SizedBox(),
              Text('TESTS', style: head, textAlign: TextAlign.end),
              Text('1 MIN', style: head, textAlign: TextAlign.end),
              Text('2 MIN', style: head, textAlign: TextAlign.end),
            ],
          ),
          row('This week', week),
          row('This month', month),
          row('All time', complete),
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({
    required this.session,
    required this.zone,
    this.isBest = false,
  });
  final RecoverySession session;
  final int zone;
  final bool isBest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final complete = session.status == RecoveryStatus.complete;
    String d(int? v) => v == null ? '—' : formatDrop(session.startHr - v);
    String pct(int? v) => v == null
        ? '—'
        : '${dropPercent(session.startHr, session.startHr - v)}%';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: () => context.push('/recovery/${session.id}'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                IconTile(
                  icon: Icons.monitor_heart_rounded,
                  color: complete ? oneMinColor(context) : muted,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1 min ${d(session.hr60)} · 2 min ${d(session.hr120)}',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        '${Fmt.shortDate(session.startedAt)}'
                        '${zone > 0 ? ' · zone $zone' : ''} · '
                        '${complete ? '${pct(session.hr60)} / ${pct(session.hr120)}' : 'not counted'}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isBest) ...[
                  StatusBadge(label: 'PB', color: theme.colorScheme.primary),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Icon(Icons.chevron_right_rounded, color: muted),
              ],
            ),
          ),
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
    title: 'No recovery tests yet',
    steps: [
      'Finish a run in zone 3 or above: a 2-minute check starts by '
          'itself. Or during a run, after a hard minute or two:',
      'Tap "Recovery test" on the run screen, then stand still (passive) '
          'or walk easily (active).',
      'After 2 minutes you\'ll hear how far your heart rate dropped. A '
          'bigger drop over the weeks usually means improving fitness.',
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
      'A training indicator, not a medical measurement.',
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
