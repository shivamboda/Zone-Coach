import 'package:flutter/material.dart';

import '../../../core/design_system/components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../sensors/heart_rate/heart_rate_provider.dart';
import '../application/run_session_controller.dart';
import '../domain/run_tracker.dart';
import 'widgets/hr_badge.dart';

/// The in-run screen: big, glanceable numbers, honest sensor status.
class LiveRunView extends StatelessWidget {
  const LiveRunView({required this.controller, super.key});

  final RunSessionController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<LiveRunState>(
      valueListenable: controller.state,
      builder: (context, s, _) {
        final theme = Theme.of(context);
        final muted = theme.colorScheme.onSurfaceVariant;
        final paused = s.phase == RunPhase.paused;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                _StatusRow(state: s),
                const Spacer(),
                Text(
                  paused
                      ? 'PAUSED'
                      : s.autoPaused
                      ? 'AUTO-PAUSED'
                      : 'TIME',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: paused || s.autoPaused ? AppColors.warning : muted,
                  ),
                ),
                Semantics(
                  label:
                      'Moving time ${Fmt.duration(s.movingTime.inMilliseconds)}',
                  excludeSemantics: true,
                  child: Text(
                    Fmt.duration(s.movingTime.inMilliseconds),
                    style: theme.textTheme.displayLarge?.copyWith(fontSize: 80),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    StatTile(
                      label: 'Distance',
                      value: Fmt.km(s.distanceM),
                      unit: 'km',
                    ),
                    StatTile(
                      label: 'Pace',
                      value: Fmt.pace(s.currentPace),
                      unit: '/km',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                _HeartRate(state: s),
                const Spacer(),
                _Controls(controller: controller, paused: paused),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.state});
  final LiveRunState state;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final (gpsLabel, gpsColor) = switch (state.gps) {
      GpsQuality.searching => ('GPS: SEARCHING', AppColors.warning),
      GpsQuality.good => ('GPS: GOOD', Theme.of(context).colorScheme.primary),
      GpsQuality.weak => ('GPS: WEAK', AppColors.warning),
      GpsQuality.lost => ('GPS: LOST', AppColors.danger),
    };
    final (hrLabel, hrColor) = !state.hasSensor
        ? ('NO HR SENSOR', muted)
        : switch (state.sensor.status) {
            SensorStatus.connected => (
              'SENSOR: CONNECTED',
              Theme.of(context).colorScheme.primary,
            ),
            SensorStatus.connecting => (
              'SENSOR: CONNECTING',
              AppColors.warning,
            ),
            SensorStatus.reconnecting => (
              'SENSOR: RECONNECTING',
              AppColors.warning,
            ),
            SensorStatus.failed => ('SENSOR: PROBLEM', AppColors.danger),
            SensorStatus.idle => ('SENSOR: OFF', muted),
          };
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      alignment: WrapAlignment.center,
      children: [
        StatusBadge(label: gpsLabel, color: gpsColor),
        StatusBadge(label: hrLabel, color: hrColor),
      ],
    );
  }
}

class _HeartRate extends StatelessWidget {
  const _HeartRate({required this.state});
  final LiveRunState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!state.hasSensor) return const SizedBox(height: 96);
    final value = state.hrStale || state.hrBpm == null
        ? '--'
        : '${state.hrBpm}';
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite,
              color: AppColors.danger.withValues(alpha: 0.9),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(value, style: theme.textTheme.displayMedium),
            Text(
              ' bpm',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        HrSourceBadge(source: state.hrSource, stale: state.hrStale),
        if (state.sensor.message != null &&
            state.sensor.status != SensorStatus.connected) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            state.sensor.message!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.controller, required this.paused});
  final RunSessionController controller;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: paused ? controller.resume : controller.pause,
            icon: Icon(paused ? Icons.play_arrow : Icons.pause),
            label: Text(paused ? 'Resume' : 'Pause'),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () => _confirmStop(context),
            icon: const Icon(Icons.stop),
            label: const Text('Finish'),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmStop(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finish run?'),
        content: const Text('Your run will be saved to this phone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep running'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finish'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.stop();
  }
}
