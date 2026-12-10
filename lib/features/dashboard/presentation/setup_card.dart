import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';

/// Where a new user is with the three things Zone Coach needs.
class SetupProgress {
  const SetupProgress({
    required this.hasSensor,
    required this.hasZones,
    required this.hasRun,
  });

  final bool hasSensor;
  final bool hasZones;
  final bool hasRun;

  int get done => [hasSensor, hasZones, hasRun].where((d) => d).length;
  bool get complete => done == 3;
}

/// "Get set up" checklist at the top of Home for new users: connect a
/// tracker, set zones, first run. Steps tick off as they are done; the card
/// goes away when all three are done or the user closes it.
class SetupCard extends ConsumerWidget {
  const SetupCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(setupHiddenProvider);
    final sensor = ref.watch(savedSensorProvider);
    final zones = ref.watch(zoneSettingsProvider);
    final runs = ref.watch(recentRunsProvider);
    // Wait for everything, so existing users never see it flash up.
    if (!hidden.hasValue ||
        !sensor.hasValue ||
        !zones.hasValue ||
        !runs.hasValue ||
        hidden.value!) {
      return const SizedBox.shrink();
    }
    final p = SetupProgress(
      hasSensor: sensor.value != null,
      hasZones: zones.value!.zones != null,
      hasRun: runs.value!.isNotEmpty,
    );
    if (p.complete) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'GET SET UP',
                  style: theme.textTheme.labelMedium?.copyWith(color: muted),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${p.done} of 3',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                SizedBox.square(
                  dimension: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    tooltip: 'Hide setup',
                    color: muted,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => ref
                        .read(settingsRepositoryProvider)
                        .setSetupHidden(true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: p.done / 3,
                minHeight: 4,
                color: AppColors.volt,
                backgroundColor: theme.colorScheme.surfaceContainerHigh,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _Step(
              number: 1,
              done: p.hasSensor,
              title: 'Connect your tracker',
              subtitle: 'Watch, band or chest strap',
              onTap: () => context.push('/sensors'),
            ),
            _Step(
              number: 2,
              done: p.hasZones,
              title: 'Set your heart-rate zones',
              subtitle: 'Just your age',
              onTap: () => context.push('/zones'),
            ),
            _Step(
              number: 3,
              done: p.hasRun,
              title: 'Go for your first run',
              subtitle: 'Zone Coach talks you through it',
              onTap: () => context.go('/run'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.done,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final int number;
  final bool done;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: done ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? AppColors.volt : null,
                border: done
                    ? null
                    : Border.all(color: theme.colorScheme.outline, width: 1.5),
              ),
              child: done
                  ? const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: AppColors.onVolt,
                    )
                  : Text(
                      '$number',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: muted,
                      ),
                    ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: done ? muted : null,
                    ),
                  ),
                  if (!done)
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                ],
              ),
            ),
            if (!done) Icon(Icons.chevron_right_rounded, color: muted),
          ],
        ),
      ),
    );
  }
}
