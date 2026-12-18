import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/activity.dart';
import '../../../core/design_system/fun_components.dart';
import '../../../core/design_system/tokens.dart';
import '../application/run_session_controller.dart';
import 'widgets/unfinished_run_banner.dart';
import '../../zone_coach/presentation/zones_screen.dart' show zoneSummary;

class PreRunView extends ConsumerWidget {
  const PreRunView({required this.starting, this.startKey, super.key});

  final bool starting;

  /// On the Start button, so the run screen can grow out of it.
  final Key? startKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sensor = ref.watch(savedSensorProvider).value;
    final voiceOn = ref.watch(voiceEnabledProvider).value ?? true;
    final indoor = ref.watch(indoorProvider).value ?? false;
    final machine = ref.watch(machineProvider).value ?? IndoorMachine.treadmill;

    final muted = theme.colorScheme.onSurfaceVariant;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        const UnfinishedRunBanner(),
        // Both selectors span the full width so their edges line up.
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Outdoor'),
                icon: Icon(Icons.landscape_rounded),
              ),
              ButtonSegment(
                value: true,
                label: Text('Indoor'),
                icon: Icon(Icons.home_rounded),
              ),
            ],
            selected: {indoor},
            onSelectionChanged: starting
                ? null
                : (s) =>
                      ref.read(settingsRepositoryProvider).setIndoor(s.first),
          ),
        ),
        if (indoor) ...[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<IndoorMachine>(
              showSelectedIcon: false,
              // Labels only: three icons + labels don't fit a phone's
              // width at larger text sizes ("Treadmill" wrapped).
              segments: [
                for (final m in IndoorMachine.values)
                  ButtonSegment(
                    value: m,
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(m.label, maxLines: 1, softWrap: false),
                    ),
                  ),
              ],
              selected: {machine},
              onSelectionChanged: starting
                  ? null
                  : (s) => ref
                        .read(settingsRepositoryProvider)
                        .setMachine(s.first),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: StartButton(
            key: startKey,
            busy: starting,
            onPressed: () => _start(context, ref),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _SetupTile(
          icon: sensor == null
              ? Icons.favorite_border_rounded
              : Icons.favorite_rounded,
          iconColor: sensor == null ? muted : AppColors.danger,
          title: sensor?.name ?? 'No heart-rate sensor',
          subtitle: sensor == null
              ? (indoor
                    ? 'Without one, only time is recorded'
                    : 'Distance and pace still work without one')
              : 'Connects when you start',
          trailing: TextButton(
            onPressed: () => context.push('/sensors'),
            child: Text(sensor == null ? 'Choose' : 'Change'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _ZoneCoachTile(hasSensor: sensor != null),
        // GhostLap races a route: nothing to race indoors.
        if (!indoor) ...[
          const SizedBox(height: AppSpacing.sm),
          const _GhostTile(),
        ] else ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            machine.isRunning
                ? 'You add the distance from the treadmill when you finish.'
                : 'Heart rate and time are recorded. You can add the '
                      "machine's distance at the end if you like.",
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ],
        // Voice is the heart of the app, so it isn't a pre-run toggle. If it
        // was switched off in Settings, say so rather than run silently.
        if (!voiceOn) ...[
          const SizedBox(height: AppSpacing.sm),
          Card(
            color: AppColors.warning.withValues(alpha: 0.14),
            child: ListTile(
              leading: const Icon(
                Icons.headset_off_rounded,
                color: AppColors.warning,
              ),
              title: const Text('Voice cues are off'),
              subtitle: const Text('You won\'t hear coaching or splits.'),
              trailing: TextButton(
                onPressed: () =>
                    ref.read(settingsRepositoryProvider).setVoiceEnabled(true),
                child: const Text('Turn on'),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final problem = await ref
        .read(runSessionProvider)
        .start(
          // Android 13+: ask once so the "recording your run" notification
          // shows.
          askNotifications: !kIsWeb && Platform.isAndroid
              ? () =>
                    const MethodChannel('zone_coach/system')
                        .invokeMethod<void>('requestNotificationPermission')
              : null,
        );
    if (!context.mounted || problem == StartProblem.none) return;
    final indoor = ref.read(indoorProvider).value ?? false;
    // Indoors, location only keeps recording alive with the screen locked.
    final why = indoor
        ? 'so recording keeps going with your screen locked'
        : 'to measure distance and pace';
    final location = ref.read(locationSourceProvider);
    final (title, body, action, open) = switch (problem) {
      StartProblem.locationServiceOff => (
        'Location is off',
        'Turn on location $why.',
        'Open settings',
        location.openLocationSettings,
      ),
      StartProblem.locationBlocked => (
        'Location permission needed',
        'Location was denied. Allow "While using the app" in app settings '
            'to record runs.',
        'App settings',
        location.openAppSettings,
      ),
      _ => (
        'Location permission needed',
        'Zone Coach needs your location while you use the app $why. '
            'It is stored only on this phone.',
        'OK',
        () async {},
      ),
    };
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              open();
            },
            child: Text(action),
          ),
        ],
      ),
    );
  }
}

class _SetupTile extends StatelessWidget {
  const _SetupTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 4,
        ),
        child: Row(
          children: [
            IconTile(icon: icon, color: iconColor),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// Choose the Zone Coach target zone (or off) right before running.
class _ZoneCoachTile extends ConsumerWidget {
  const _ZoneCoachTile({required this.hasSensor});
  final bool hasSensor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final s = ref.watch(zoneSettingsProvider).value;
    final zones = s?.zones;
    final target = s?.targetZone ?? 2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconTile(
                  icon: Icons.track_changes_rounded,
                  color: zones != null && target > 0
                      ? AppPalette.of(context).zone(target)
                      : muted,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Zone Coach', style: theme.textTheme.titleMedium),
                      Text(
                        !hasSensor
                            ? 'Needs a heart-rate sensor'
                            : (s == null ? '…' : zoneSummary(s)),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/zones'),
                  child: Text(zones == null ? 'Set up' : 'Zones'),
                ),
              ],
            ),
            if (zones != null && hasSensor) ...[
              const SizedBox(height: AppSpacing.md),
              // One compact row: Off, 1–5, each zone in its own colour.
              Row(
                children: [
                  for (var z = 0; z <= 5; z++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: _ZoneOption(
                          label: z == 0 ? 'Off' : '$z',
                          color: z == 0
                              ? muted
                              : AppPalette.of(context).zone(z),
                          selected: target == z,
                          onTap: () => ref
                              .read(settingsRepositoryProvider)
                              .setTargetZone(z),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// GhostLap status before the run: auto, a picked run, or off.
class _GhostTile extends ConsumerWidget {
  const _GhostTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final g = ref.watch(ghostSettingsProvider).value;
    final enabled = g?.enabled ?? true;
    final picked = g?.nextRunId;
    final subtitle = !enabled
        ? 'Off'
        : picked != null
        ? 'Racing the run you picked'
        : 'Automatic on known routes';
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 4,
        ),
        child: Row(
          children: [
            IconTile(
              icon: Icons.blur_on_rounded,
              color: enabled ? theme.colorScheme.primary : muted,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('GhostLap', style: theme.textTheme.titleMedium),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            if (picked != null && enabled)
              TextButton(
                onPressed: () =>
                    ref.read(settingsRepositoryProvider).setGhostNextRun(null),
                child: const Text('Clear'),
              ),
            Switch(
              value: enabled,
              onChanged: (v) =>
                  ref.read(settingsRepositoryProvider).setGhostEnabled(v),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneOption extends StatelessWidget {
  const _ZoneOption({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label == 'Off' ? 'Zone Coach off' : 'Target zone $label',
      excludeSemantics: true,
      child: Material(
        color: selected ? color : theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: selected
                      ? AppColors.onVolt
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
