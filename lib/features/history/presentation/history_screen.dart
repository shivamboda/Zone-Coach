import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/utils/activity.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import 'run_list_tile.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(allRunsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: runs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.history_rounded,
              title: 'No runs yet',
              message:
                  'Every run you record is saved here, on this phone '
                  'only.',
            );
          }
          // Group by month (runs are already newest first).
          final groups = <(int, int), List<Run>>{};
          for (final r in list) {
            groups
                .putIfAbsent((r.startedAt.year, r.startedAt.month), () => [])
                .add(r);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              for (final MapEntry(key: (year, month), value: runs)
                  in groups.entries) ...[
                _MonthHeader(title: '${_months[month - 1]} $year', runs: runs),
                for (final r in runs) RunListTile(run: r),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.title, required this.runs});
  final String title;
  final List<Run> runs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final km = runs
        .where((r) => r.isRunning)
        .fold<double>(0, (s, r) => s + r.distanceM);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, AppSpacing.lg, 0, AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
          Text(
            '${Fmt.km(km)} km · ${runs.length} '
            '${runs.length == 1 ? 'session' : 'sessions'}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
