import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/fun_components.dart';
import '../../../core/design_system/tokens.dart';
import '../application/run_session_controller.dart';
import 'widgets/unfinished_run_banner.dart';

class PreRunView extends ConsumerWidget {
  const PreRunView({required this.starting, super.key});

  final bool starting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sensor = ref.watch(savedSensorProvider).value;
    final voiceOn = ref.watch(voiceEnabledProvider).value ?? true;

    final muted = theme.colorScheme.onSurfaceVariant;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        const UnfinishedRunBanner(),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: StartButton(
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
              ? 'Distance and pace still work without one'
              : 'Connects when you start',
          trailing: TextButton(
            onPressed: () => context.push('/sensors'),
            child: Text(sensor == null ? 'Choose' : 'Change'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _SetupTile(
          icon: voiceOn ? Icons.headphones_rounded : Icons.headset_off_rounded,
          iconColor: voiceOn ? theme.colorScheme.primary : muted,
          title: 'Voice cues',
          subtitle: voiceOn ? 'Splits and alerts in your earbuds' : 'Off',
          trailing: Switch(
            value: voiceOn,
            onChanged: (v) =>
                ref.read(settingsRepositoryProvider).setVoiceEnabled(v),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Keeps recording with your screen locked.',
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final problem = await ref.read(runSessionProvider).start();
    if (!context.mounted || problem == StartProblem.none) return;
    final location = ref.read(locationSourceProvider);
    final (title, body, action, open) = switch (problem) {
      StartProblem.locationServiceOff => (
        'Location is off',
        'Turn on location so Zone Coach can measure distance and pace.',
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
        'Zone Coach needs your location while you use the app to measure '
            'distance and pace. It is stored only on this phone.',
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
