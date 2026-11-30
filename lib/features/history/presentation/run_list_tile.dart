import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/formatters.dart';

/// One row in a list of runs: date, distance, time and pace.
class RunListTile extends StatelessWidget {
  const RunListTile({required this.run, super.key});

  final Run run;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pace = Fmt.pace(
      Fmt.paceFrom(metres: run.distanceM, movingMs: run.movingTimeMs),
    );
    return ListTile(
      leading: const Icon(Icons.directions_run),
      title: Text(
        '${Fmt.km(run.distanceM)} km',
        style: theme.textTheme.titleMedium,
      ),
      subtitle: Text(
        '${Fmt.shortDate(run.startedAt)} · '
        '${Fmt.duration(run.movingTimeMs)} · $pace /km'
        '${run.avgHr != null ? ' · ${run.avgHr} bpm' : ''}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/runs/${run.id}'),
    );
  }
}
