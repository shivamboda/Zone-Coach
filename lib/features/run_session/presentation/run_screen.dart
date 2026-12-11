import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../application/run_session_controller.dart';
import 'live_run_view.dart';
import 'pre_run_view.dart';
import 'run_summary_view.dart';
import 'share/share_run_screen.dart';

/// The Run tab: shows set-up, the live run, or the summary depending on
/// where the run session is.
class RunScreen extends ConsumerWidget {
  const RunScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(runSessionProvider);
    return ValueListenableBuilder<LiveRunState>(
      valueListenable: controller.state,
      builder: (context, s, _) => switch (s.phase) {
        RunPhase.idle || RunPhase.starting => Scaffold(
          appBar: AppBar(title: const Text('Run')),
          body: PreRunView(starting: s.phase == RunPhase.starting),
        ),
        RunPhase.running ||
        RunPhase.paused => Scaffold(body: LiveRunView(controller: controller)),
        RunPhase.finished => Scaffold(
          appBar: AppBar(
            title: const Text('Run saved'),
            actions: [ShareRunButton(runId: s.runId!)],
          ),
          body: RunSummaryView(
            runId: s.runId!,
            justFinished: true,
            onDone: controller.reset,
            onDeleted: controller.reset,
          ),
        ),
      },
    );
  }
}
