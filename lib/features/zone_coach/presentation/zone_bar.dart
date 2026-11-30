import 'package:flutter/material.dart';

import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../domain/zone_coach.dart';

/// Five coloured segments; the current zone is tall and bright, the target
/// zone is outlined. Readable at a glance mid-run.
class ZoneBar extends StatelessWidget {
  const ZoneBar({
    required this.currentZone,
    required this.targetZone,
    required this.status,
    super.key,
  });

  /// 0–5 or null when unknown (no reading / stale).
  final int? currentZone;
  final int? targetZone;
  final ZoneStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = switch (status) {
      ZoneStatus.inZone => ('IN ZONE', theme.colorScheme.primary),
      ZoneStatus.above => ('ABOVE TARGET', AppColors.danger),
      ZoneStatus.below => ('BELOW TARGET', AppColors.zones[1]),
      ZoneStatus.unknown => (null, theme.colorScheme.onSurfaceVariant),
    };
    return Semantics(
      label: currentZone == null
          ? 'Heart rate zone unknown'
          : 'Zone $currentZone'
                '${targetZone == null ? '' : ', target zone $targetZone'}',
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            children: [
              for (var z = 1; z <= 5; z++)
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    height: z == currentZone ? 40 : 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.zones[z - 1].withValues(
                        alpha: z == currentZone ? 1 : 0.28,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      border: z == targetZone
                          ? Border.all(
                              color: theme.colorScheme.onSurface,
                              width: 2,
                            )
                          : null,
                    ),
                    child: Text(
                      'Z$z',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: z == currentZone
                            ? AppColors.onVolt
                            : theme.colorScheme.onSurface,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (label != null) ...[
            const SizedBox(height: AppSpacing.sm),
            StatusBadge(label: label, color: color),
          ],
        ],
      ),
    );
  }
}
