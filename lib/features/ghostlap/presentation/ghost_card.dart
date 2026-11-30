import 'package:flutter/material.dart';

import '../../../core/design_system/tokens.dart';
import '../../run_session/application/run_session_controller.dart';

/// Live race status: "12 s ahead of Tue 24 Nov".
class GhostCard extends StatelessWidget {
  const GhostCard({required this.ghost, super.key});
  final GhostLive ghost;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gap = ghost.gapSeconds;
    final ahead = gap != null && gap > 1;
    final behind = gap != null && gap < -1;
    final color = ahead
        ? theme.colorScheme.primary
        : behind
        ? AppColors.danger
        : theme.colorScheme.onSurfaceVariant;
    final text = gap == null
        ? 'Racing your ${ghost.label} ghost'
        : ahead
        ? '${gap}s ahead of your ${ghost.label} ghost'
        : behind
        ? '${-gap}s behind your ${ghost.label} ghost'
        : 'Level with your ${ghost.label} ghost';
    final metres = ghost.gapMetres;
    return Semantics(
      liveRegion: true,
      label: text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.blur_on_rounded, color: color),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                text +
                    (metres == null || metres.abs() < 5
                        ? ''
                        : ' · ${metres.abs()} m'),
                style: theme.textTheme.titleMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
