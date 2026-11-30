import 'package:flutter/material.dart';

import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../domain/hr_zones.dart';
import '../domain/zone_coach.dart';

/// Five zone blocks, readable at a glance mid-run:
/// * the **current** zone is wider, taller and fully coloured;
/// * the **target** zone has a white outline and a small "TARGET" tag;
/// * each block shows its bpm range (when zones are set up).
class ZoneBar extends StatelessWidget {
  const ZoneBar({
    required this.currentZone,
    required this.targetZone,
    required this.status,
    this.zones,
    super.key,
  });

  /// 0 = below zone 1, 1–5, or null when unknown (no reading / stale).
  final int? currentZone;
  final int? targetZone;
  final ZoneStatus status;
  final HrZones? zones;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = switch (status) {
      ZoneStatus.inZone => ('IN TARGET ZONE', theme.colorScheme.primary),
      ZoneStatus.above => ('ABOVE TARGET — EASE OFF', AppColors.danger),
      ZoneStatus.below => ('BELOW TARGET', AppColors.zones[1]),
      ZoneStatus.unknown => (
        currentZone == 0 ? 'BELOW ZONE 1 — WARMING UP' : null,
        theme.colorScheme.onSurfaceVariant,
      ),
    };
    return Semantics(
      label: currentZone == null
          ? 'Heart rate zone unknown'
          : currentZone == 0
          ? 'Below zone 1'
          : 'Zone $currentZone'
                '${targetZone == null ? '' : ', target zone $targetZone'}',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 76,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var z = 1; z <= 5; z++)
                  Expanded(
                    flex: z == currentZone ? 2 : 1,
                    child: _Block(
                      zone: z,
                      current: z == currentZone,
                      target: z == targetZone,
                      range: zones == null
                          ? null
                          : '${zones!.lower(z)}–${zones!.upper(z)}',
                    ),
                  ),
              ],
            ),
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

class _Block extends StatelessWidget {
  const _Block({
    required this.zone,
    required this.current,
    required this.target,
    this.range,
  });

  final int zone;
  final bool current;
  final bool target;
  final String? range;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppColors.zones[zone - 1];
    final fg = current ? AppColors.onVolt : theme.colorScheme.onSurface;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      height: current ? 76 : 64,
      decoration: BoxDecoration(
        color: current ? color : color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(14),
        border: target
            ? Border.all(color: theme.colorScheme.onSurface, width: 2.5)
            : null,
        boxShadow: current
            ? [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 16)]
            : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      // Shrinks the text rather than overflowing on narrow phones.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Z$zone',
              style:
                  (current
                          ? theme.textTheme.titleLarge
                          : theme.textTheme.titleMedium)
                      ?.copyWith(color: fg, fontWeight: FontWeight.w800),
            ),
            if (range != null)
              FittedBox(
                child: Text(
                  range!,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: fg.withValues(alpha: current ? 0.85 : 0.7),
                    letterSpacing: 0,
                  ),
                ),
              ),
            if (target && !current)
              Text(
                'TARGET',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontSize: 9,
                  letterSpacing: 0.8,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
