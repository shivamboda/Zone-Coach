import 'package:flutter/material.dart';

import '../../../core/design_system/tokens.dart';
import '../../run_session/application/run_session_controller.dart';

/// Live race status. One line: the gap, big; who you're racing, small.
class GhostCard extends StatelessWidget {
  const GhostCard({required this.ghost, super.key});
  final GhostLive ghost;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final gap = ghost.gapSeconds;
    final ahead = gap != null && gap > 1;
    final behind = gap != null && gap < -1;
    final color = ahead
        ? theme.colorScheme.primary
        : behind
        ? AppColors.danger
        : theme.colorScheme.onSurface;
    final big = gap == null
        ? '—'
        : ahead
        ? '+${gap}s'
        : behind
        ? '−${-gap}s'
        : 'Level';
    final label = gap == null
        ? 'Ghost · ${ghost.label}'
        : '${ahead
              ? 'ahead of'
              : behind
              ? 'behind'
              : 'with'} ${ghost.label}';
    return Semantics(
      liveRegion: true,
      label: '$big $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.blur_on_rounded, size: 20, color: muted),
            const SizedBox(width: AppSpacing.sm),
            Text(
              big,
              style: theme.textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
