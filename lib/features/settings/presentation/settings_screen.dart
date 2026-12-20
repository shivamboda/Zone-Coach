import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/tokens.dart';
import '../data/settings_repository.dart';
import '../../run_session/application/run_session_controller.dart';

/// Settings in the style of modern system settings: compact one-line rows,
/// the current value on the right, quiet section labels.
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
    final afterRun = ref.watch(recoveryAfterRunProvider).value ?? true;
    final zones = ref.watch(zoneSettingsProvider).value?.zones;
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
                icon: Icons.favorite_border,
                title: 'Sensor',
                value: sensor?.name ?? 'None',
                onTap: () => context.push('/sensors'),
              ),
              _Row(
                icon: Icons.monitor_heart_outlined,
                title: 'Zones',
                value: zones == null ? 'Set up' : 'Max ${zones.maxHr}',
                onTap: () => context.push('/zones'),
              ),
              _Row(
                icon: Icons.pause_circle_outline,
                title: 'Auto-pause',
                trailing: Switch(
                  value: autoPause,
                  onChanged: repo.setAutoPause,
                ),
              ),
              _Row(
                icon: Icons.monitor_heart_outlined,
                title: 'Recovery check after runs',
                trailing: Switch(
                  value: afterRun,
                  onChanged: repo.setRecoveryAfterRun,
                ),
              ),
            ],
          ),
          _Section(
            title: 'Voice',
            children: [
              _Row(
                icon: Icons.headphones_outlined,
                title: 'Voice cues',
                trailing: Switch(
                  value: voiceOn,
                  onChanged: repo.setVoiceEnabled,
                ),
              ),
            ],
          ),
          _Section(
            title: 'GhostLap',
            children: [
              _Row(
                icon: Icons.blur_on,
                title: 'Race your ghost',
                trailing: Switch(
                  value: ghost.enabled,
                  onChanged: repo.setGhostEnabled,
                ),
              ),
              if (ghost.enabled) ...[
                _MenuRow<bool>(
                  icon: Icons.emoji_events_outlined,
                  title: 'Ghost',
                  value: ghost.raceBest,
                  options: const {true: 'Best run', false: 'Last run'},
                  onChanged: repo.setGhostRaceBest,
                ),
                _MenuRow<int>(
                  icon: Icons.straighten_outlined,
                  title: 'Updates every',
                  value: ghost.intervalM,
                  options: const {250: '250 m', 500: '500 m', 1000: '1 km'},
                  onChanged: repo.setGhostInterval,
                ),
                _Row(
                  icon: Icons.timer_outlined,
                  title: 'Time gap',
                  trailing: Switch(
                    value: ghost.sayGap,
                    onChanged: repo.setGhostSayGap,
                  ),
                ),
                _Row(
                  icon: Icons.favorite_border,
                  title: 'Heart-rate gap',
                  trailing: Switch(
                    value: ghost.sayHr,
                    onChanged: repo.setGhostSayHr,
                  ),
                ),
              ],
            ],
          ),
          _Section(
            title: 'General',
            children: [
              _MenuRow<ThemeMode>(
                icon: Icons.contrast,
                title: 'Appearance',
                value: mode,
                options: const {
                  ThemeMode.system: 'System',
                  ThemeMode.light: 'Light',
                  ThemeMode.dark: 'Dark',
                },
                onChanged: repo.setThemeMode,
              ),
              _Row(
                icon: Icons.ios_share_outlined,
                title: 'Export data',
                onTap: () => ref.read(exportServiceProvider).shareAll(),
              ),
              _Row(
                icon: Icons.description_outlined,
                title: 'Licences',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Zone Coach',
                ),
              ),
            ],
          ),
          _Section(
            title: '',
            children: [
              _Row(
                icon: Icons.delete_outline,
                title: 'Delete all data',
                destructive: true,
                onTap: () => _confirmDeleteAll(context, ref),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Zone Coach · Your data stays on this phone.\n'
            'Not affiliated with any device maker.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAll(BuildContext context, WidgetRef ref) async {
    final session = ref.read(runSessionProvider);
    bool recording() =>
        session.state.value.isActive ||
        session.state.value.phase == RunPhase.starting;
    if (recording()) {
      // Deleting now would also delete the run being recorded.
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('You\'re recording'),
          content: const Text(
            'Finish what you\'re recording first, then delete your data.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all data?'),
        content: const Text(
          'Every run, route, recovery test and setting on this phone will be '
          'permanently deleted.',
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
    if (confirmed != true || recording()) return;
    await ref.read(databaseProvider).deleteEverything();
    // A finished run still open on the Run tab no longer exists.
    session.reset();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('All data deleted')));
    }
  }
}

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
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.md,
                bottom: AppSpacing.sm,
              ),
              child: Text(
                title.toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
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
                      indent: 56,
                      color: theme.colorScheme.outline.withValues(alpha: 0.5),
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

/// One compact line: icon, title, then a value / control / chevron.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.value,
    this.trailing,
    this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final color = destructive
        ? theme.colorScheme.error
        : theme.colorScheme.onSurface;
    final style = theme.textTheme.bodyLarge!.copyWith(fontSize: 16);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md, right: 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: destructive ? color : muted),
              const SizedBox(width: AppSpacing.md),
              // With no value to show, the title may wrap on narrow phones.
              if (value == null)
                Expanded(
                  child: Text(title, style: style.copyWith(color: color)),
                )
              else ...[
                Text(title, style: style.copyWith(color: color)),
                const SizedBox(width: AppSpacing.md),
                // Values line up on the right, shortening with … if needed.
                Expanded(
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: style.copyWith(color: muted),
                  ),
                ),
              ],
              if (trailing != null)
                trailing!
              else if (onTap != null && !destructive)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(Icons.chevron_right_rounded, color: muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row whose value is chosen from a small menu.
class _MenuRow<T> extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopupMenuButton<T>(
      initialValue: value,
      onSelected: onChanged,
      position: PopupMenuPosition.under,
      offset: const Offset(1000, 0), // aligns the menu to the right edge
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      itemBuilder: (_) => [
        for (final e in options.entries)
          PopupMenuItem(
            value: e.key,
            child: Row(
              children: [
                Expanded(child: Text(e.value)),
                if (e.key == value)
                  Icon(Icons.check_rounded, color: theme.colorScheme.primary),
              ],
            ),
          ),
      ],
      child: IgnorePointer(
        child: _Row(
          icon: icon,
          title: title,
          value: options[value],
          trailing: Icon(
            Icons.unfold_more_rounded,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          onTap: () {},
        ),
      ),
    );
  }
}
