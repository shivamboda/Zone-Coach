import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../data/recovery_repository.dart';
import 'recovery_check_card.dart';
import 'recovery_screen.dart' show oneMinColor, twoMinColor;

class _DetailData {
  const _DetailData(
    this.session,
    this.curve,
    this.best,
    this.bestCurve,
    this.zone,
  );
  final RecoverySession session;
  final int? zone;
  final RecoveryCurve curve;
  final RecoverySession? best;
  final RecoveryCurve bestCurve;
}

final _detailProvider = FutureProvider.autoDispose.family<_DetailData?, String>(
  (ref, id) async {
    final repo = ref.watch(recoveryRepositoryProvider);
    final s = await repo.getSession(id);
    if (s == null) return null;
    // Personal best of the same type to compare against.
    final all = await ref.watch(recoverySessionsProvider.future);
    final zones = (await ref.watch(zoneSettingsProvider.future)).zones;
    int? zoneOf(RecoverySession o) => o.startZone ?? zones?.zoneOf(o.startHr);
    // Same type, started in the same zone: like with like.
    final same = all.where(
      (o) =>
          o.mode == s.mode &&
          zoneOf(o) == zoneOf(s) &&
          (o.walked ?? false) == (s.walked ?? false) &&
          o.status == RecoveryStatus.complete &&
          o.id != s.id,
    );
    RecoverySession? best;
    for (final o in same) {
      if (best == null || o.startHr - o.hr60! > best.startHr - best.hr60!) {
        best = o;
      }
    }
    return _DetailData(
      s,
      await repo.loadCurve(s),
      best,
      best == null ? const [] : await repo.loadCurve(best),
      zoneOf(s),
    );
  },
);

class RecoveryDetailScreen extends ConsumerWidget {
  const RecoveryDetailScreen({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_detailProvider(id));
    return Scaffold(
      appBar: AppBar(title: const Text('Check')),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (d) => d == null
            ? const EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Not found',
                message: 'This test may have been deleted.',
              )
            : _Body(data: d),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.data});
  final _DetailData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final s = data.session;
    final all = ref.watch(recoverySessionsProvider).value ?? const [];
    final zones = ref.watch(zoneSettingsProvider).value?.zones;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        RecoveryHero(
          session: s,
          zone: data.zone ?? 0,
          usual: usualDrop(comparableBefore(s, all, zones)),
          label: switch (s.mode) {
            RecoveryMode.passive => 'STANDING TEST',
            RecoveryMode.active => 'WALKING TEST',
            RecoveryMode.afterRun => 'CHECK',
          },
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: 'Heart rate',
          child: data.curve.isEmpty
              ? Text(
                  'No readings saved',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                )
              : _CurveChart(
                  curve: data.curve,
                  compare: data.bestCurve,
                  compareLabel: data.best == null
                      ? null
                      : 'Best (${Fmt.shortDate(data.best!.startedAt)})',
                ),
        ),
        if (s.runId != null) ...[
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: () => context.push('/runs/${s.runId}'),
            icon: const Icon(Icons.directions_run_rounded),
            label: const Text('View run'),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          onPressed: () => _delete(context, ref),
          child: const Text('Delete'),
        ),
      ],
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this check?'),
        content: const Text("It can't be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(recoveryRepositoryProvider).delete(data.session.id);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _CurveChart extends StatelessWidget {
  const _CurveChart({
    required this.curve,
    required this.compare,
    required this.compareLabel,
  });
  final RecoveryCurve curve;
  final RecoveryCurve compare;
  final String? compareLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    LineChartBarData line(
      RecoveryCurve c,
      Color color, {
      bool dashed = false,
    }) => LineChartBarData(
      spots: [for (final p in c) FlSpot(p.$1, p.$2.toDouble())],
      color: color,
      barWidth: dashed ? 2 : 3,
      dashArray: dashed ? [6, 4] : null,
      dotData: const FlDotData(show: false),
      isCurved: true,
      preventCurveOverShooting: true,
    );
    VerticalLine mark(double x, Color c) => VerticalLine(
      x: x,
      color: c.withValues(alpha: 0.8),
      strokeWidth: 2,
      dashArray: [4, 4],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 200,
          child: LineChart(
            LineChartData(
              minX: -10,
              maxX: 125,
              lineBarsData: [
                if (compare.isNotEmpty) line(compare, muted, dashed: true),
                line(curve, theme.colorScheme.primary),
              ],
              extraLinesData: ExtraLinesData(
                verticalLines: [
                  mark(60, oneMinColor(context)),
                  mark(120, twoMinColor(context)),
                ],
              ),
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: const FlTitlesData(
                topTitles: AxisTitles(),
                rightTitles: AxisTitles(),
                bottomTitles: AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: true, reservedSize: 36),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Marks at 1 and 2 min'
          '${compareLabel == null ? '' : ' · grey: $compareLabel'}',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}
