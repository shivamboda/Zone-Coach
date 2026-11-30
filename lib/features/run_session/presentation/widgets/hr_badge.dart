import 'package:flutter/material.dart';

import '../../../../core/database/tables.dart';
import '../../../../core/design_system/components.dart';
import '../../../../core/design_system/tokens.dart';

/// Always tells the user how trustworthy the heart-rate number is.
class HrSourceBadge extends StatelessWidget {
  const HrSourceBadge({required this.source, required this.stale, super.key});

  final HrSourceKind? source;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    if (source == HrSourceKind.simulated) {
      return const StatusBadge(label: 'SIMULATED', color: AppColors.warning);
    }
    if (stale || source == null) {
      return const StatusBadge(label: 'NO SIGNAL', color: AppColors.danger);
    }
    if (source == HrSourceKind.healthPlatform) {
      return const StatusBadge(label: 'DELAYED', color: AppColors.warning);
    }
    return StatusBadge(
      label: 'LIVE',
      color: Theme.of(context).colorScheme.primary,
    );
  }
}
