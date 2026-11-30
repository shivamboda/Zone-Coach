import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/fun_components.dart';
import '../../../core/design_system/tokens.dart';
import '../../run_session/domain/spoken.dart';
import '../data/settings_repository.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final repo = ref.read(settingsRepositoryProvider);
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final sensor = ref.watch(savedSensorProvider).value;
    final voiceOn = ref.watch(voiceEnabledProvider).value ?? true;
    final autoPause = ref.watch(autoPauseProvider).value ?? false;
    final zoneSettings = ref.watch(zoneSettingsProvider).value;
    final zones = zoneSettings?.zones;
    final ghost =
        ref.watch(ghostSettingsProvider).value ?? const GhostSettings();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: [
          _Section(
            title: 'Running',
            children: [
              _Row(
                icon: Icons.favorite_rounded,
                color: AppColors.danger,
                title: 'Heart-rate sensor',
                subtitle: sensor?.name ?? 'None selected',
                onTap: () => context.push('/sensors'),
              ),
              _Row(
                icon: Icons.monitor_heart_rounded,
                color: AppColors.zones[2],
                title: 'Heart-rate zones',
                subtitle: zones == null
                    ? 'Not set up'
                    : 'Max ${zones.maxHr} bpm'
                          '${zones.estimated ? ' · estimated from age' : ''}',
                onTap: () => context.push('/zones'),
              ),
              _Row(
                icon: Icons.pause_circle_rounded,
                color: AppColors.warning,
                title: 'Auto-pause',
                subtitle: autoPause
                    ? 'Clock stops after 30 s standing still'
                    : 'Off — clock keeps running through short stops',
                trailing: Switch(
                  value: autoPause,
                  onChanged: repo.setAutoPause,
                ),
              ),
            ],
          ),
          _Section(
            title: 'Voice',
            children: [
              _Row(
                icon: Icons.headphones_rounded,
                title: 'Voice cues',
                subtitle: 'Splits, coaching and alerts in your earbuds',
                trailing: Switch(
                  value: voiceOn,
                  onChanged: repo.setVoiceEnabled,
                ),
              ),
              _Row(
                icon: Icons.play_circle_rounded,
                title: 'Test voice',
                subtitle: 'Hear a sample announcement',
                onTap: () {
                  final s = Spoken.splitUtterance(
                    km: 2,
                    duration: const Duration(minutes: 5, seconds: 32),
                    avgHr: 152,
                  );
                  ref.read(voiceOutputProvider).speak(s.text, clips: s.clips);
                },
              ),
            ],
          ),
          _Section(
            title: 'GhostLap',
            children: [
              _Row(
                icon: Icons.blur_on_rounded,
                title: 'Race your ghost',
                subtitle: 'On routes you\'ve run before',
                trailing: Switch(
                  value: ghost.enabled,
                  onChanged: repo.setGhostEnabled,
                ),
              ),
              if (ghost.enabled) ...[
                _Choice<bool>(
                  label: 'Ghost to race',
                  value: ghost.raceBest,
                  options: const {true: 'Your best', false: 'Your last run'},
                  onChanged: repo.setGhostRaceBest,
                ),
                _Choice<int>(
                  label: 'Update every',
                  value: ghost.intervalM,
                  options: const {250: '250 m', 500: '500 m', 1000: '1 km'},
                  onChanged: repo.setGhostInterval,
                ),
                _Row(
                  icon: Icons.timer_rounded,
                  title: 'Say time ahead or behind',
                  trailing: Switch(
                    value: ghost.sayGap,
                    onChanged: repo.setGhostSayGap,
                  ),
                ),
                _Row(
                  icon: Icons.favorite_border_rounded,
                  title: 'Compare heart rate',
                  trailing: Switch(
                    value: ghost.sayHr,
                    onChanged: repo.setGhostSayHr,
                  ),
                ),
              ],
            ],
          ),
          _Section(
            title: 'Appearance',
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('System'),
                    ),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => repo.setThemeMode(s.first),
                ),
              ),
            ],
          ),
          _Section(
            title: 'Your data',
            children: [
              const _Row(
                icon: Icons.lock_rounded,
                title: 'Stored only on this phone',
                subtitle: 'No account, no cloud, no analytics.',
              ),
              _Row(
                icon: Icons.ios_share_rounded,
                title: 'Export all data',
                subtitle: 'Runs and recovery tests as CSV',
                onTap: () => ref.read(exportServiceProvider).shareAllCsv(),
              ),
              _Row(
                icon: Icons.battery_charging_full_rounded,
                title: 'Battery settings',
                subtitle:
                    'If recording stops when locked, set battery to '
                    '"Unrestricted"',
                onTap: () => ref.read(locationSourceProvider).openAppSettings(),
              ),
              _Row(
                icon: Icons.delete_forever_rounded,
                color: theme.colorScheme.error,
                title: 'Delete all data',
                titleColor: theme.colorScheme.error,
                subtitle: 'Runs, routes, recovery tests and settings',
                onTap: () => _confirmDeleteAll(context, ref),
              ),
            ],
          ),
          _Section(
            title: 'About',
            children: [
              _Row(
                icon: Icons.description_rounded,
                title: 'Open-source licences',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Zone Coach',
                ),
              ),
              const _Row(
                icon: Icons.info_rounded,
                title: 'Not affiliated with Google or Fitbit',
                subtitle:
                    'Fitbit is a trademark of Google LLC. Zone Coach uses '
                    'Fitbit Air\'s standard Bluetooth heart-rate sharing.',
              ),
            ],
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

/// A titled group of settings in one card.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.xs,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              title.toUpperCase(),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 72,
                      color: theme.colorScheme.outline.withValues(alpha: 0.6),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One setting: tinted icon, title, optional subtitle and trailing control.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.color,
    this.titleColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 4,
        ),
        child: Row(
          children: [
            IconTile(icon: icon, color: color),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: titleColor,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}

/// A labelled segmented choice, with the selector on its own line so it
/// never squeezes the label.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        72,
        AppSpacing.sm + 4,
        AppSpacing.md,
        AppSpacing.sm + 4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<T>(
              showSelectedIcon: false,
              segments: [
                for (final e in options.entries)
                  ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {value},
              onSelectionChanged: (s) => onChanged(s.first),
            ),
          ),
        ],
      ),
    );
  }
}
