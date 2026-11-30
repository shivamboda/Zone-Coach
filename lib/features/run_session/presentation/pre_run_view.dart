import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components.dart';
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

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        const UnfinishedRunBanner(),
        SectionCard(
          title: 'Heart-rate sensor',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    sensor == null ? Icons.favorite_border : Icons.favorite,
                    color: sensor == null
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      sensor?.name ?? 'None selected',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push('/sensors'),
                    child: Text(sensor == null ? 'Choose' : 'Change'),
                  ),
                ],
              ),
              if (sensor == null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'You can run without one; distance and pace still work.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          child: Row(
            children: [
              const Icon(Icons.headphones),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text('Voice cues', style: theme.textTheme.titleMedium),
              ),
              Switch(
                value: voiceOn,
                onChanged: (v) =>
                    ref.read(settingsRepositoryProvider).setVoiceEnabled(v),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton.icon(
          onPressed: starting ? null : () => _start(context, ref),
          icon: starting
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.play_arrow),
          label: Text(starting ? 'Starting…' : 'Start run'),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Recording continues with your screen locked. Android shows a '
          '"recording" notification while a run is in progress.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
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
