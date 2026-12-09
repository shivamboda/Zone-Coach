import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/utils/activity.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/machine_icon.dart';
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
    // Lead with time when there's no running distance: an indoor session
    // before its distance is typed in, or an elliptical/bike session.
    final noDistance = run.indoor && (run.distanceM == 0 || !run.isRunning);
    final machine = run.indoorMachine;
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
                    color: theme.brightness == Brightness.light
                        ? accentTint(context, theme.colorScheme.primary).fill
                        : theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: shape != null && shape.length > 1
                      ? RouteShape(path: shape, strokeWidth: 2)
                      : Center(
                          child: machine == null
                              ? Icon(
                                  Icons.directions_run_rounded,
                                  color: theme.colorScheme.primary,
                                )
                              : MachineIcon(
                                  machine,
                                  size: 46,
                                  color: theme.colorScheme.primary,
                                ),
                        ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Short title ("Evening run", "Evening workout"): the
                      // machine is in the line below, and the long names
                      // ("Evening elliptical workout · Tue 8 Dec") wrapped.
                      Text(
                        '${Fmt.runTitle(run.startedAt, noun: run.isRunning ? 'run' : 'workout')} · '
                        '${Fmt.shortDate(run.startedAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                        !noDistance
                            ? '${machine == null ? '' : '${machine.label} · '}'
                                  '${Fmt.duration(run.movingTimeMs)} · $pace /km'
                            : run.distanceM > 0
                            ? '${machine!.label} · ${Fmt.km(run.distanceM)} km'
                            : run.isRunning
                            ? 'Distance not added'
                            : machine!.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
