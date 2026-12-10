import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../zone_coach/domain/hr_zones.dart';

/// Where a new user is with the three things Zone Coach needs.
class SetupProgress {
  const SetupProgress({
    required this.hasSensor,
    required this.hasZones,
    required this.hasRun,
  });

  final bool hasSensor;
  final bool hasZones;
  final bool hasRun;

  int get done => [hasSensor, hasZones, hasRun].where((d) => d).length;
  bool get complete => done == 3;
}

/// "Get set up" checklist at the top of Home for new users: connect a
/// tracker, set zones, first run. Steps tick off as they are done; the card
/// goes away when all three are done or the user closes it.
class SetupCard extends ConsumerWidget {
  const SetupCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(setupHiddenProvider);
    final sensor = ref.watch(savedSensorProvider);
    final zones = ref.watch(zoneSettingsProvider);
    final runs = ref.watch(recentRunsProvider);
    // Wait for everything, so existing users never see it flash up.
    if (!hidden.hasValue ||
        !sensor.hasValue ||
        !zones.hasValue ||
        !runs.hasValue ||
        hidden.value!) {
      return const SizedBox.shrink();
    }
    final z = zones.value!;
    final p = SetupProgress(
      hasSensor: sensor.value != null,
      hasZones: z.zones != null,
      hasRun: runs.value!.isNotEmpty,
    );
    if (p.complete) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'GET SET UP',
                  style: theme.textTheme.labelMedium?.copyWith(color: muted),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${p.done} of 3',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                SizedBox.square(
                  dimension: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    tooltip: 'Hide setup',
                    color: muted,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => ref
                        .read(settingsRepositoryProvider)
                        .setSetupHidden(true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: p.done / 3,
                minHeight: 4,
                color: AppColors.volt,
                backgroundColor: theme.colorScheme.surfaceContainerHigh,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _Step(
              number: 1,
              done: p.hasSensor,
              title: 'Connect your tracker',
              subtitle: 'Watch, band or chest strap',
              doneText: sensor.value?.name,
              onTap: () => context.push('/sensors'),
            ),
            _Step(
              number: 2,
              done: p.hasZones,
              title: 'Add your age',
              subtitle: 'Sets your heart-rate zones',
              doneText: z.age != null
                  ? 'Age ${z.age}'
                  : (z.measuredMaxHr != null
                        ? 'Max heart rate ${z.measuredMaxHr}'
                        : null),
              onTap: () => showAgeSheet(context),
            ),
            _Step(
              number: 3,
              done: p.hasRun,
              title: 'Go for your first run',
              subtitle: 'Zone Coach talks you through it',
              onTap: () => context.go('/run'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.done,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.doneText,
  });

  final int number;
  final bool done;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Shown under a finished step (e.g. the tracker's name, "Age 35").
  final String? doneText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: done ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? AppColors.volt : null,
                border: done
                    ? null
                    : Border.all(color: theme.colorScheme.outline, width: 1.5),
              ),
              child: done
                  ? const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: AppColors.onVolt,
                    )
                  : Text(
                      '$number',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: muted,
                      ),
                    ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: done ? muted : null,
                    ),
                  ),
                  if (!done || doneText != null)
                    Text(
                      done ? doneText! : subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                ],
              ),
            ),
            if (!done) Icon(Icons.chevron_right_rounded, color: muted),
          ],
        ),
      ),
    );
  }
}

/// Asks for the user's age in a small sheet and saves it (sets the zones).
Future<void> showAgeSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const _AgeSheet(),
);

class _AgeSheet extends ConsumerStatefulWidget {
  const _AgeSheet();

  @override
  ConsumerState<_AgeSheet> createState() => _AgeSheetState();
}

class _AgeSheetState extends ConsumerState<_AgeSheet> {
  final _age = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _age.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = int.tryParse(_age.text.trim());
    if (n == null || !HrZones.isPlausibleAge(n)) {
      setState(() => _error = 'Enter an age between 10 and 100');
      return;
    }
    await ref.read(settingsRepositoryProvider).setAge(n);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('How old are you?', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Zone Coach uses your age to work out your heart-rate zones. '
            'It stays on this phone.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _age,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: InputDecoration(
              labelText: 'Age',
              suffixText: 'years',
              errorText: _error,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
    );
  }
}
