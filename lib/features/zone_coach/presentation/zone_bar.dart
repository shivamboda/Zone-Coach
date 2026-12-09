import 'package:flutter/material.dart';

import '../../../core/design_system/tokens.dart';
import '../domain/hr_zones.dart';
import '../domain/zone_coach.dart';

/// One slim, glanceable zone strip:
/// * a line of text: the current zone (in its colour) and the target range;
/// * five thin segments, the target one outlined;
/// * a marker at your heart rate, so you can see how far off target you are.
class ZoneBar extends StatelessWidget {
  const ZoneBar({
    required this.currentZone,
    required this.targetZone,
    required this.status,
    this.zones,
    this.bpm,
    super.key,
  });

  /// 0 = below zone 1, 1–5, or null when unknown (no reading / stale).
  final int? currentZone;
  final int? targetZone;
  final ZoneStatus status;
  final HrZones? zones;

  /// Current heart rate, for the marker. Null hides it.
  final int? bpm;

  static const _barHeight = 8.0;
  static const _gap = 4.0;
  static const _marker = 16.0;

  /// Marker position as a fraction of the whole bar (segments are equal
  /// width, so the position is interpolated inside the current zone).
  double? _position() {
    final z = zones;
    final b = bpm;
    if (z == null || b == null) return null;
    if (b < z.lower(1)) return 0;
    if (b >= z.maxHr) return 1;
    final zone = z.zoneOf(b);
    final lo = z.lower(zone);
    final hi = z.upper(zone) + 1;
    final within = ((b - lo) / (hi - lo)).clamp(0.0, 1.0);
    return (zone - 1 + within) / 5;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final zoneColor = currentZone != null && currentZone! > 0
        ? AppPalette.of(context).zone(currentZone!)
        : muted;
    final zoneLabel = switch (currentZone) {
      null => 'No zone',
      0 => 'Below zone 1',
      final z => 'Zone $z',
    };
    final target = zones != null && targetZone != null
        ? 'target ${zones!.lower(targetZone!)}–${zones!.upper(targetZone!)}'
        : targetZone != null
        ? 'target zone $targetZone'
        : null;
    final pos = _position();

    return Semantics(
      label: currentZone == null
          ? 'Heart rate zone unknown'
          : '$zoneLabel'
                '${targetZone == null ? '' : ', target zone $targetZone'}'
                '${switch (status) {
                  ZoneStatus.inZone => ', in target',
                  ZoneStatus.above => ', above target',
                  ZoneStatus.below => ', below target',
                  ZoneStatus.unknown => '',
                }}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: zoneLabel,
                  style: TextStyle(
                    color: zoneColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (target != null)
                  TextSpan(
                    text: '  ·  $target',
                    style: TextStyle(color: muted),
                  ),
              ],
            ),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: _marker,
            child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    Row(
                      children: [
                        for (var z = 1; z <= 5; z++) ...[
                          if (z > 1) const SizedBox(width: _gap),
                          Expanded(child: _segment(theme, z)),
                        ],
                      ],
                    ),
                    if (pos != null)
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeOutCubic,
                        left: (pos * w - _marker / 2).clamp(0, w - _marker),
                        child: Container(
                          width: _marker,
                          height: _marker,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.onSurface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.scaffoldBackgroundColor,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(ThemeData theme, int z) {
    final color = (theme.extension<AppPalette>() ?? AppPalette.dark).zone(z);
    final current = z == currentZone;
    final isTarget = z == targetZone;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      height: _barHeight,
      decoration: BoxDecoration(
        color: current || isTarget ? color : color.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(_barHeight / 2),
      ),
    );
  }
}
