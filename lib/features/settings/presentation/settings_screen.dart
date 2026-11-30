import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/tokens.dart';
import '../../run_session/domain/spoken.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final sensor = ref.watch(savedSensorProvider).value;
    final voiceOn = ref.watch(voiceEnabledProvider).value ?? true;
    final autoPause = ref.watch(autoPauseProvider).value ?? false;
    final zoneSettings = ref.watch(zoneSettingsProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _Header('Appearance'),
          Padding(
            padding: AppSpacing.page,
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('System')),
                ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
              ],
              selected: {mode},
              onSelectionChanged: (s) =>
                  ref.read(settingsRepositoryProvider).setThemeMode(s.first),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const _Header('Running'),
          ListTile(
            leading: const Icon(Icons.favorite_border),
            title: const Text('Heart-rate sensor'),
            subtitle: Text(sensor?.name ?? 'None selected'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/sensors'),
          ),
          ListTile(
            leading: const Icon(Icons.monitor_heart_outlined),
            title: const Text('Heart-rate zones'),
            subtitle: Text(
              zoneSettings?.zones == null
                  ? 'Not set up'
                  : 'Max ${zoneSettings!.zones!.maxHr} bpm'
                        '${zoneSettings.zones!.estimated ? ' (estimated)' : ''}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/zones'),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.headphones),
            title: const Text('Voice cues'),
            subtitle: const Text(
              'Splits and sensor status through your earbuds',
            ),
            value: voiceOn,
            onChanged: (v) =>
                ref.read(settingsRepositoryProvider).setVoiceEnabled(v),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.pause_circle_outline),
            title: const Text('Auto-pause'),
            subtitle: const Text(
              'Stop the clock after 30 s standing still. Off: the clock keeps '
              'running through short stops.',
            ),
            value: autoPause,
            onChanged: (v) =>
                ref.read(settingsRepositoryProvider).setAutoPause(v),
          ),
          ListTile(
            leading: const Icon(Icons.record_voice_over_outlined),
            title: const Text('Test voice'),
            subtitle: const Text('Hear a sample run announcement'),
            trailing: const Icon(Icons.play_arrow_rounded),
            onTap: () {
              final s = Spoken.splitUtterance(
                km: 2,
                duration: const Duration(minutes: 5, seconds: 32),
                avgHr: 152,
              );
              ref.read(voiceOutputProvider).speak(s.text, clips: s.clips);
            },
          ),
          ListTile(
            leading: const Icon(Icons.battery_alert_outlined),
            title: const Text('Battery settings'),
            subtitle: const Text(
              'If recording stops when your screen is locked, set Zone '
              'Coach\'s battery usage to "Unrestricted" in App info.',
            ),
            onTap: () => ref.read(locationSourceProvider).openAppSettings(),
          ),
          const SizedBox(height: AppSpacing.lg),
          const _Header('Your data'),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Stored only on this phone'),
            subtitle: Text(
              'No account, no cloud and no analytics. Your runs and heart-rate '
              'data never leave this device.',
            ),
          ),
          ListTile(
            leading: Icon(Icons.delete_forever, color: theme.colorScheme.error),
            title: Text(
              'Delete all data',
              style: TextStyle(color: theme.colorScheme.error),
            ),
            subtitle: const Text('Runs, routes, recovery tests and settings'),
            onTap: () => _confirmDeleteAll(context, ref),
          ),
          const SizedBox(height: AppSpacing.lg),
          const _Header('About'),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Open-source licences'),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Zone Coach',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Not affiliated with Google or Fitbit'),
            subtitle: Text(
              'Fitbit is a trademark of Google LLC. This app connects to '
              'Fitbit Air through its standard Bluetooth heart-rate sharing.',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all data?'),
        content: const Text(
          'This permanently deletes every run, route, recovery test and '
          'setting on this phone. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(databaseProvider).deleteEverything();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('All data deleted')));
    }
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
