import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../settings/data/settings_repository.dart';
import '../domain/hr_zones.dart';

/// Set age or a measured max heart rate, and see the resulting zones.
class ZonesScreen extends ConsumerStatefulWidget {
  const ZonesScreen({super.key});

  @override
  ConsumerState<ZonesScreen> createState() => _ZonesScreenState();
}

class _ZonesScreenState extends ConsumerState<ZonesScreen> {
  final _age = TextEditingController();
  final _max = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _age.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _saveAge(String v) async {
    final n = int.tryParse(v);
    await ref
        .read(settingsRepositoryProvider)
        .setAge(n != null && HrZones.isPlausibleAge(n) ? n : null);
  }

  Future<void> _saveMax(String v) async {
    final n = int.tryParse(v);
    await ref
        .read(settingsRepositoryProvider)
        .setMeasuredMaxHr(n != null && HrZones.isPlausibleMax(n) ? n : null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final s = ref.watch(zoneSettingsProvider).value;
    if (s != null && !_loaded) {
      _loaded = true;
      _age.text = s.age?.toString() ?? '';
      _max.text = s.measuredMaxHr?.toString() ?? '';
    }
    final zones = s?.zones;

    return Scaffold(
      appBar: AppBar(title: const Text('Heart-rate zones')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(
            'Zones are based on your maximum heart rate. Enter your age for '
            'an estimate, or your measured max if you know it — it is more '
            'accurate.',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _NumberField(
                  controller: _age,
                  label: 'Age',
                  onChanged: _saveAge,
                  validator: (n) =>
                      HrZones.isPlausibleAge(n) ? null : 'Between 10 and 100',
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _NumberField(
                  controller: _max,
                  label: 'Max HR',
                  helper: 'Optional, if measured',
                  suffix: 'bpm',
                  onChanged: _saveMax,
                  validator: (n) =>
                      HrZones.isPlausibleMax(n) ? null : 'Between 120 and 230',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (zones == null)
            const EmptyState(
              icon: Icons.monitor_heart_outlined,
              title: 'Enter your age',
              message: 'Your five zones will appear here.',
            )
          else ...[
            Row(
              children: [
                Text(
                  'Max ${zones.maxHr} bpm',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(width: AppSpacing.sm),
                if (zones.estimated)
                  const StatusBadge(
                    label: 'ESTIMATED FROM AGE',
                    color: AppColors.warning,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            for (var z = 5; z >= 1; z--) _ZoneRow(zones: zones, zone: z),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Zone 2 is the classic "easy run" zone: you can hold a '
              'conversation. Most of your running should be here.',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.onChanged,
    required this.validator,
    this.suffix,
    this.helper,
  });

  final String? helper;

  final TextEditingController controller;
  final String label;
  final String? suffix;
  final ValueChanged<String> onChanged;
  final String? Function(int) validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (v) {
        if (v == null || v.isEmpty) return null;
        final n = int.tryParse(v);
        return n == null ? 'Numbers only' : validator(n);
      },
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        suffixText: suffix,
        border: const OutlineInputBorder(),
      ),
      onChanged: onChanged,
    );
  }
}

class _ZoneRow extends StatelessWidget {
  const _ZoneRow({required this.zones, required this.zone});
  final HrZones zones;
  final int zone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppColors.zones[zone - 1];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$zone',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.onVolt,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  HrZones.names[zone - 1],
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                '${zones.lower(zone)}–${zones.upper(zone)} bpm',
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Exposed for the Run screen: settings summary helper.
String zoneSummary(ZoneSettings s) {
  final z = s.zones;
  if (z == null) return 'Set up your zones first';
  if (s.targetZone == 0) return 'Off';
  return 'Zone ${s.targetZone} · ${z.lower(s.targetZone)}–'
      '${z.upper(s.targetZone)} bpm';
}
