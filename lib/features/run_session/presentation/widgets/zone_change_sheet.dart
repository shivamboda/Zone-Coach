import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design_system/tokens.dart';
import '../../../zone_coach/domain/hr_zones.dart';
import '../../application/run_session_controller.dart';

/// Opens the zone picker. Reached only by holding the zone bar, so a
/// brush against the screen mid-run can't change anything.
Future<void> showZoneChangeSheet(
  BuildContext context,
  RunSessionController controller,
) {
  HapticFeedback.mediumImpact();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    // Above the tab bar, so every option (incl. Coach off) is reachable.
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => ZoneChangeSheet(controller: controller),
  );
}

class ZoneChangeSheet extends StatelessWidget {
  const ZoneChangeSheet({required this.controller, super.key});

  final RunSessionController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final s = controller.state.value;
    final zones = s.zones;
    final current = s.targetZone ?? 0;
    final palette = AppPalette.of(context);

    Widget option(int z) {
      final selected = z == current;
      final range = zones == null || z == 0
          ? 'No zone cues'
          : '${zones.lower(z)}–${zones.upper(z)} bpm · ${HrZones.names[z - 1]}';
      return ListTile(
        minTileHeight: 64,
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: z == 0
              ? theme.colorScheme.surfaceContainerHigh
              : palette.zone(z),
          child: Text(
            z == 0 ? '–' : '$z',
            style: theme.textTheme.titleMedium?.copyWith(
              color: z == 0 ? muted : Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        title: Text(
          z == 0 ? 'Coach off' : 'Zone $z',
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Text(range, style: TextStyle(color: muted)),
        trailing: selected
            ? Icon(Icons.check_rounded, color: theme.colorScheme.onSurface)
            : null,
        onTap: () {
          HapticFeedback.selectionClick();
          controller.changeTargetZone(z);
          Navigator.pop(context);
        },
      );
    }

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Change target zone', style: theme.textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(
                  'For this run only',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ],
            ),
          ),
          for (var z = 1; z <= 5; z++) option(z),
          option(0),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}
