import 'package:flutter/material.dart';

import '../../../core/utils/activity.dart';
import '../../../core/database/tables.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../run_session/application/run_session_controller.dart';
import '../domain/recovery_test.dart';

/// Button shown mid-run to start a recovery test.
class RecoveryTestButton extends StatelessWidget {
  const RecoveryTestButton({required this.controller, super.key});
  final RunSessionController controller;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => _choose(context),
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      icon: const Icon(Icons.timer_rounded),
      label: const Text('Recovery test'),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final mode = await showModalBottomSheet<RecoveryMode>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Recovery test', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Start right after a hard effort. Measures how far your '
                  'heart rate drops in 1 and 2 minutes. Choose the same type '
                  'each time so results are comparable.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(ctx, RecoveryMode.passive),
                  icon: const Icon(Icons.accessibility_new_rounded),
                  label: const Text('Passive: stand still'),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(ctx, RecoveryMode.active),
                  icon: const Icon(Icons.directions_walk_rounded),
                  label: Text(
                    (controller.state.value.machine?.isRunning ?? true)
                        ? 'Active: walk slowly'
                        : 'Active: keep moving easily',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (mode == null) return;
    final ok = controller.startRecovery(mode);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No recent heart rate. Check your sensor.'),
        ),
      );
    }
  }
}

/// Shown in place of the heart-rate block while a test runs.
class RecoveryLivePanel extends StatelessWidget {
  const RecoveryLivePanel({
    required this.recovery,
    required this.onCancel,
    this.walking = true,
    super.key,
  });

  final RecoveryLive recovery;
  final VoidCallback onCancel;

  /// Active recovery is walking, except on an elliptical or bike.
  final bool walking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final total = RecoveryTest.secondMark.inSeconds;
    final secs = recovery.elapsed.inSeconds.clamp(0, total);
    final remaining = total - secs;
    final drop = recovery.currentHr == null
        ? null
        : recovery.startHr - recovery.currentHr!;
    return SectionCard(
      child: Row(
        children: [
          SizedBox.square(
            dimension: 88,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: secs / total,
                    strokeWidth: 8,
                    backgroundColor: theme.colorScheme.surfaceContainerHigh,
                  ),
                ),
                Text(
                  '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}',
                  style: theme.textTheme.titleLarge,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (recovery.mode) {
                  RecoveryMode.passive => 'RECOVERY · STAND STILL',
                  RecoveryMode.afterRun => 'RECOVERY CHECK · STAND OR WALK',
                  RecoveryMode.active =>
                    walking
                        ? 'RECOVERY · WALK EASILY'
                        : 'RECOVERY · MOVE EASILY',
                }, style: theme.textTheme.labelMedium?.copyWith(color: muted)),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'From ${recovery.startHr} bpm'
                  '${recovery.currentHr == null ? '' : ' → ${recovery.currentHr}'}',
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  drop == null
                      ? 'Waiting for heart rate…'
                      : 'Dropped $drop bpm'
                            '${recovery.hr60 == null ? '' : ' · 1 min: ${recovery.startHr - recovery.hr60!}'}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                TextButton(onPressed: onCancel, child: const Text('Cancel')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
