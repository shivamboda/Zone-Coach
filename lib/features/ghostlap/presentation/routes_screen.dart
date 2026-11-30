import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../settings/data/settings_repository.dart';
import '../data/route_repository.dart';
import '../domain/route_geometry.dart';
import 'route_shape.dart';

final routeShapeProvider = FutureProvider.autoDispose
    .family<List<LatLon>, String>(
      (ref, routeId) => ref.watch(routeRepositoryProvider).routeShape(routeId),
    );

/// GhostLap home: the courses you've run more than once.
class RoutesScreen extends ConsumerWidget {
  const RoutesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider);
    // Help text follows the user's GhostLap settings.
    final g = ref.watch(ghostSettingsProvider).value ?? const GhostSettings();
    final every = g.intervalM >= 1000
        ? '${g.intervalM ~/ 1000} km'
        : '${g.intervalM} m';
    final which = g.raceBest ? 'your best run' : 'your last run';
    return Scaffold(
      appBar: AppBar(title: const Text('GhostLap')),
      body: routes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (list) => list.isEmpty
            ? GuideEmptyState(
                icon: Icons.blur_on_rounded,
                title: 'Race your past self',
                steps: [
                  'Run any course — a park loop, your usual 5 km.',
                  'Run it again. Zone Coach spots that it\'s the same route.',
                  'From the third time on, your ghost ($which) races you, '
                      'with updates in your earbuds every $every.',
                ],
                footnote:
                    'Routes are matched automatically, even with '
                    'GPS wobble. Everything stays on your phone.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                children: [
                  Text(
                    'Routes are detected automatically. Start running one and '
                    'your ghost joins you after the first 300 m.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final r in list) _RouteCard(item: r),
                ],
              ),
      ),
    );
  }
}

class _RouteCard extends ConsumerWidget {
  const _RouteCard({required this.item});
  final RouteWithCount item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final shape = ref.watch(routeShapeProvider(item.route.id)).value;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: () => context.push('/routes/${item.route.id}'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: shape == null
                      ? null
                      : RouteShape(path: shape, strokeWidth: 2.5),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.route.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        '${Fmt.km(item.route.distanceM)} km · '
                        '${item.runCount} ${item.runCount == 1 ? 'run' : 'runs'}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (item.bestTimeMs != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        StatusBadge(
                          label: 'BEST ${Fmt.duration(item.bestTimeMs!)}',
                          color: theme.colorScheme.primary,
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
