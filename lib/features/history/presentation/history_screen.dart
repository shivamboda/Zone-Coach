import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import 'run_list_tile.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(allRunsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: runs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.history,
                title: 'No runs yet',
                message:
                    'Every run you record is saved here, on this phone '
                    'only.',
              )
            : ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, i) => RunListTile(run: list[i]),
              ),
      ),
    );
  }
}
