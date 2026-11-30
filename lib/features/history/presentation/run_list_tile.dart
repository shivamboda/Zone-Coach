import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/fun_components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';

/// One run as a card: date, distance, time, pace and heart rate.
class RunListTile extends StatelessWidget {
  const RunListTile({required this.run, super.key});

  final Run run;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final pace = Fmt.pace(
      Fmt.paceFrom(metres: run.distanceM, movingMs: run.movingTimeMs),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: () => context.push('/runs/${run.id}'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                const IconTile(icon: Icons.directions_run_rounded),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${Fmt.km(run.distanceM)} km',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${Fmt.shortDate(run.startedAt)}\n'
                        '${Fmt.duration(run.movingTimeMs)} · $pace /km',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (run.avgHr != null) ...[
                  const Icon(
                    Icons.favorite_rounded,
                    size: 16,
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: 4),
                  Text('${run.avgHr}', style: theme.textTheme.titleMedium),
                ],
                const SizedBox(width: AppSpacing.xs),
                Icon(Icons.chevron_right_rounded, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
