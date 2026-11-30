import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import '../../../core/utils/formatters.dart';

/// GhostLap home: the routes you have run more than once.
class RoutesScreen extends ConsumerWidget {
  const RoutesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routes = ref.watch(routesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('GhostLap')),
      body: routes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.route_outlined,
                title: 'No routes yet',
                message:
                    'Run the same course twice and it appears here. '
                    'Next time, you race your previous run, with updates '
                    'in your earbuds every 500 m.',
              )
            : ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, i) {
                  final r = list[i];
                  return ListTile(
                    leading: const Icon(Icons.route),
                    title: Text(r.route.name),
                    subtitle: Text(
                      '${Fmt.km(r.route.distanceM)} km · '
                      '${r.runCount} ${r.runCount == 1 ? 'run' : 'runs'}',
                    ),
                  );
                },
              ),
      ),
    );
  }
}
