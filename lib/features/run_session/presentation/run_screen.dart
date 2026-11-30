import 'package:flutter/material.dart';

import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';

/// Pre-run screen.
///
/// Run recording (GPS, heart-rate sensor, voice) is built in Milestone 2.
/// Until then this screen states plainly that recording is unavailable
/// instead of showing a button that does nothing.
class RunScreen extends StatelessWidget {
  const RunScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Run')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const SectionCard(
            title: 'Before you start',
            child: Column(
              children: [
                _ReadinessRow(
                  icon: Icons.gps_fixed,
                  label: 'GPS',
                  status: 'Not available yet',
                ),
                SizedBox(height: AppSpacing.md),
                _ReadinessRow(
                  icon: Icons.favorite_border,
                  label: 'Heart-rate sensor',
                  status: 'Not available yet',
                ),
                SizedBox(height: AppSpacing.md),
                _ReadinessRow(
                  icon: Icons.headphones,
                  label: 'Voice cues',
                  status: 'Not available yet',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Run recording is under development. It will connect to your '
            'Fitbit Air (via Share heart rate) or any Bluetooth heart-rate '
            'strap, and keep working with your screen locked.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({
    required this.icon,
    required this.label,
    required this.status,
  });

  final IconData icon;
  final String label;
  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
        StatusBadge(
          label: status.toUpperCase(),
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ],
    );
  }
}
