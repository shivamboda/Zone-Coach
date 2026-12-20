import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/liquid_nav_bar.dart';
import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/activity.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/fun_components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../history/presentation/run_list_tile.dart';
import '../../run_session/presentation/widgets/unfinished_run_banner.dart';
import 'setup_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static String _greeting(DateTime now) => now.hour < 12
      ? 'Good morning'
      : now.hour < 18
      ? 'Good afternoon'
      : 'Good evening';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final now = ref.watch(clockProvider)();
    final week = ref.watch(weeklySummaryProvider);
    final recent = ref.watch(recentRunsProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.xl,
                    ),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  Fmt.shortDate(now).toUpperCase(),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: muted,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  _greeting(now),
                                  style: theme.textTheme.headlineMedium,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHigh,
                            ),
                            tooltip: 'Settings',
                            icon: const Icon(Icons.settings_rounded),
                            onPressed: () => context.push('/settings'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const UnfinishedRunBanner(),
                      const SetupCard(),
                      SectionCard(
                        child: week.when(
                          loading: () => const SizedBox(
                            height: 180,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          error: (e, _) => Text('Could not load: $e'),
                          data: (s) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'THIS WEEK',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: _Reading(
                                      label: 'Running',
                                      metres: s.distanceM,
                                      color: AppPalette.of(context).data,
                                    ),
                                  ),
                                  Expanded(
                                    child: _Reading(
                                      label: 'Machines',
                                      metres: s.machineDistanceM,
                                      color: AppPalette.of(context).machine,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              WeekBars(
                                values: s.dailyDistanceM,
                                machine: s.dailyMachineM,
                                todayIndex: now.weekday - 1,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              Row(
                                children: [
                                  Expanded(
                                    child: StatTile(
                                      label: 'Sessions',
                                      value: '${s.runCount}',
                                    ),
                                  ),
                                  Expanded(
                                    child: StatTile(
                                      label: 'Time',
                                      value: Fmt.duration(s.movingTimeMs),
                                    ),
                                  ),
                                  Expanded(
                                    child: StatTile(
                                      label: 'Avg pace',
                                      value: Fmt.pace(s.avgPaceSecPerKm),
                                      unit: '/km',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Recent sessions',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      recent.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('Could not load: $e'),
                        data: (runs) => runs.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.md,
                                ),
                                child: Text(
                                  'No runs yet. Your first one will show up here.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: muted,
                                  ),
                                ),
                              )
                            : Column(
                                children: [
                                  for (final r in runs) RunListTile(run: r),
                                ],
                              ),
                      ),
                    ],
                  ),
                  // The list fades out behind the pinned button.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 24,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              theme.scaffoldBackgroundColor.withValues(
                                alpha: 0,
                              ),
                              theme.scaffoldBackgroundColor,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Pinned in thumb reach, clear of the tab bar's raised bubble.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                LiquidNavBar.bubbleClearance,
              ),
              child: _StartRunCard(onTap: () => context.go('/run')),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one loud element on Home: start a run, showing what's set up.
class _StartRunCard extends ConsumerWidget {
  const _StartRunCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sensor = ref.watch(savedSensorProvider).value;
    final zone = ref.watch(zoneSettingsProvider).value;
    final indoor = ref.watch(indoorProvider).value ?? false;
    final machine = indoor
        ? (ref.watch(machineProvider).value ?? IndoorMachine.treadmill)
        : null;
    final details = [
      ?machine?.label,
      if (zone != null && zone.coachOn) 'Zone ${zone.targetZone}',
      sensor?.name ?? 'No sensor',
    ].join(' · ');
    return Material(
      color: AppColors.volt,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 10,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (machine?.isRunning ?? true)
                          ? 'Start a run'
                          : 'Start a workout',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: AppColors.onVolt,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.onVolt.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.onVolt,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: AppColors.volt,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the week's two headline numbers. The dot matches its bars in the
/// chart below, so the pair doubles as the chart's legend.
class _Reading extends StatelessWidget {
  const _Reading({
    required this.label,
    required this.metres,
    required this.color,
  });

  final String label;
  final double metres;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      label: '$label ${Fmt.km(metres)} kilometres this week',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(color: muted),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: Fmt.km(metres),
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextSpan(
                  text: ' km',
                  style: theme.textTheme.titleMedium?.copyWith(color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
