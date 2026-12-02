import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../ghostlap/domain/route_geometry.dart';
import '../../ghostlap/presentation/route_shape.dart';

/// A run's route outline (thinned), for thumbnails.
final runShapeProvider = FutureProvider.autoDispose
    .family<List<LatLon>, String>(
      (ref, runId) =>
          ref.watch(routeRepositoryProvider).runPath(runId, every: 5),
    );

/// Full-detail route for the run summary.
final runDetailShapeProvider = FutureProvider.autoDispose
    .family<List<LatLon>, String>(
      (ref, runId) =>
          ref.watch(routeRepositoryProvider).runPath(runId, every: 1),
    );

/// One run as a card: route thumbnail, distance, title, time and pace.
class RunListTile extends ConsumerWidget {
  const RunListTile({required this.run, super.key});

  final Run run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final pace = Fmt.pace(
      Fmt.paceFrom(metres: run.distanceM, movingMs: run.movingTimeMs),
    );
    final shape = run.indoor ? null : ref.watch(runShapeProvider(run.id)).value;
    // A treadmill run before its distance is typed in: lead with time.
    final noDistance = run.indoor && run.distanceM == 0;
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
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: shape != null && shape.length > 1
                      ? RouteShape(path: shape, strokeWidth: 2)
                      : Icon(
                          run.indoor
                              ? Icons.home_rounded
                              : Icons.directions_run_rounded,
                          color: theme.colorScheme.primary,
                        ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${Fmt.runTitle(run.startedAt, indoor: run.indoor)} · '
                        '${Fmt.shortDate(run.startedAt)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: muted,
                          letterSpacing: 0.2,
                        ),
                      ),
                      Text(
                        noDistance
                            ? Fmt.duration(run.movingTimeMs)
                            : '${Fmt.km(run.distanceM)} km',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        noDistance
                            ? 'Distance not added'
                            : '${Fmt.duration(run.movingTimeMs)} · $pace /km',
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
