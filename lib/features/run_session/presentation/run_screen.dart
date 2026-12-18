import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../application/run_session_controller.dart';
import 'live_run_view.dart';
import 'pre_run_view.dart';
import 'run_summary_view.dart';
import 'share/share_run_screen.dart';
import '../../../core/design_system/tokens.dart';
import '../../recovery/presentation/recovery_live_panel.dart';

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
          body: Column(
            children: [
              // The recovery check right after finishing.
              if (s.recovery != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    0,
                  ),
                  child: RecoveryLivePanel(
                    recovery: s.recovery!,
                    onCancel: () => _skipCheck(context, controller),
                  ),
                ),
              Expanded(
                child: RunSummaryView(
                  runId: s.runId!,
                  justFinished: true,
                  // Done mid-check asks first: a tired runner taps it
                  // without thinking.
                  onDone: () async {
                    if (controller.state.value.recovery == null ||
                        await _skipCheck(context, controller)) {
                      controller.reset();
                    }
                  },
                  onDeleted: controller.reset,
                ),
              ),
            ],
          ),
        ),
      },
    );
  }
}

/// Asks before stopping the recovery check. True if it was stopped.
Future<bool> _skipCheck(
  BuildContext context,
  RunSessionController controller,
) async {
  final skip = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Skip the recovery check?'),
      content: const Text(
        "It takes two minutes of standing still. If you skip it, it isn't "
        'saved.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Skip'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Keep checking'),
        ),
      ],
    ),
  );
  if (skip != true) return false;
  controller.cancelRecovery();
  return true;
}
