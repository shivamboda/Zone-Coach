import 'package:flutter/material.dart';

import '../../../core/database/tables.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../run_session/application/run_session_controller.dart';
import '../domain/recovery_test.dart';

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
                  RecoveryMode.afterRun => 'RECOVERY CHECK · STAND STILL',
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
                TextButton(
                  onPressed: onCancel,
                  child: Text(
                    recovery.mode == RecoveryMode.afterRun
                        ? 'Skip check'
                        : 'Cancel',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
