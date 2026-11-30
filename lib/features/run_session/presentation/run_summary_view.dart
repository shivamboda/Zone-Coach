import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../data/run_recorder.dart';

/// Details of one saved run. Used after finishing a run and from History.
class RunSummaryView extends ConsumerWidget {
  const RunSummaryView({
    required this.runId,
    required this.onDone,
    required this.onDeleted,
    super.key,
  });

  final String runId;
  final VoidCallback onDone;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(runDetailsProvider(runId));
    return details.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorState(message: '$e'),
      data: (d) => d == null
          ? const EmptyState(
              icon: Icons.search_off,
              title: 'Run not found',
              message: 'It may have been deleted.',
            )
          : _Body(
              details: d,
              onDone: onDone,
              onDelete: () => _delete(context, ref),
            ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this run?'),
        content: const Text(
          'The run, its route and heart-rate data are permanently deleted.',
        ),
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
    await ref.read(runRecorderProvider).delete(runId);
    ref.invalidate(runDetailsProvider(runId));
    onDeleted();
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.details,
    required this.onDone,
    required this.onDelete,
  });

  final RunDetails details;
  final VoidCallback onDone;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final run = details.run;
    final q = details.hrQuality;
    final pace = Fmt.paceFrom(
      metres: run.distanceM,
      movingMs: run.movingTimeMs,
    );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          Fmt.shortDate(run.startedAt),
          style: theme.textTheme.titleMedium?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          child: Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.lg,
            children: [
              StatTile(
                label: 'Distance',
                value: Fmt.km(run.distanceM),
                unit: 'km',
              ),
              StatTile(label: 'Time', value: Fmt.duration(run.movingTimeMs)),
              StatTile(label: 'Avg pace', value: Fmt.pace(pace), unit: '/km'),
              if (run.avgHr != null)
                StatTile(label: 'Avg HR', value: '${run.avgHr}', unit: 'bpm'),
              if (run.maxHr != null)
                StatTile(label: 'Max HR', value: '${run.maxHr}', unit: 'bpm'),
            ],
          ),
        ),
        if (run.hrSource == HrSourceKind.simulated) ...[
          const SizedBox(height: AppSpacing.sm),
          const StatusBadge(
            label: 'HEART RATE WAS SIMULATED',
            color: AppColors.warning,
          ),
        ],
        if (details.splits.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: 'Splits',
            child: Column(
              children: [
                for (final s in details.splits)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        SizedBox(width: 56, child: Text('km ${s.index}')),
                        Expanded(
                          child: Text(
                            Fmt.duration(s.duration.inMilliseconds),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: 'Sensor quality',
          child: DefaultTextStyle.merge(
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GPS: ${details.gpsPointCount} points, '
                  '${details.gpsRejectedCount} rejected as inaccurate.',
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  q.sampleCount == 0
                      ? 'Heart rate: no readings received.'
                      : 'Heart rate: ${q.sampleCount} readings, typically every '
                            '${_secs(q.medianInterval)}; longest gap '
                            '${_secs(q.longestGap)}; ${q.gapsOver10s} gaps over 10 s.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton(onPressed: onDone, child: const Text('Done')),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: onDelete,
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          child: const Text('Delete run'),
        ),
      ],
    );
  }

  static String _secs(Duration? d) =>
      d == null ? '—' : '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s';
}
