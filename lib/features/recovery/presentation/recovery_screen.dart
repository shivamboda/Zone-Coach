import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/design_system/components.dart';
import '../../../core/utils/formatters.dart';

class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(recoverySessionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Recovery')),
      body: sessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(message: '$e'),
        data: (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.monitor_heart_outlined,
                title: 'No recovery tests yet',
                message:
                    'After a hard effort during a run, a recovery test '
                    'measures how far your heart rate drops after 1 and 2 '
                    'minutes. It is a training insight, not a medical '
                    'measurement.',
              )
            : ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, i) => _SessionTile(session: list[i]),
              ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session});

  final RecoverySession session;

  String _drop(int? later) =>
      later == null ? '—' : '${session.startHr - later}';

  @override
  Widget build(BuildContext context) {
    final mode = session.mode == RecoveryMode.active ? 'Active' : 'Passive';
    final incomplete = session.status == RecoveryStatus.incomplete;
    return ListTile(
      title: Text(
        '1 min: ${_drop(session.hr60)} bpm · '
        '2 min: ${_drop(session.hr120)} bpm',
      ),
      subtitle: Text(
        '${Fmt.shortDate(session.startedAt)} · $mode · from '
        '${session.startHr} bpm${incomplete ? ' · incomplete' : ''}',
      ),
    );
  }
}
