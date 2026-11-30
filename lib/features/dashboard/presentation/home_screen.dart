import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../history/presentation/run_list_tile.dart';
import '../../run_session/presentation/widgets/unfinished_run_banner.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(weeklySummaryProvider);
    final recent = ref.watch(recentRunsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('This week'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const UnfinishedRunBanner(),
          SectionCard(
            child: week.when(
              loading: () => const SizedBox(
                height: 72,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text('Could not load: $e'),
              data: (s) => Wrap(
                spacing: AppSpacing.xl,
                runSpacing: AppSpacing.md,
                children: [
                  StatTile(
                    label: 'Distance',
                    value: Fmt.km(s.distanceM),
                    unit: 'km',
                  ),
                  StatTile(label: 'Runs', value: '${s.runCount}'),
                  StatTile(
                    label: 'Avg pace',
                    value: Fmt.pace(s.avgPaceSecPerKm),
                    unit: '/km',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: 'Recent runs',
            child: recent.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Could not load: $e'),
              data: (runs) => runs.isEmpty
                  ? Text(
                      'No runs yet. Head to the Run tab to record your first.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    )
                  : Column(
                      children: [for (final r in runs) RunListTile(run: r)],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
