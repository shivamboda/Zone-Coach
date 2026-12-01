import 'package:flutter/material.dart';

import '../../../core/design_system/fun_components.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../sensors/heart_rate/heart_rate_provider.dart';
import '../application/run_session_controller.dart';
import '../domain/run_tracker.dart';
import 'widgets/hr_badge.dart';
import '../../ghostlap/presentation/ghost_card.dart';
import '../../recovery/presentation/recovery_live_panel.dart';
import '../../zone_coach/presentation/zone_bar.dart';

/// The in-run screen: huge glanceable numbers, honest sensor status, and
/// controls that are hard to trigger by accident.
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
        // Glow follows the heart-rate zone colour when known — the whole
        // screen tells you your effort at a glance.
        final glow = paused || s.autoPaused
            ? AppColors.warning
            : (s.currentZone != null && s.currentZone! > 0
                  ? AppColors.zones[s.currentZone! - 1]
                  : theme.colorScheme.primary);
        return DecoratedBox(
          // One soft glow from the top, tinted by state: running vs paused.
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -1.1),
              radius: 1.1,
              colors: [
                glow.withValues(alpha: 0.16),
                theme.scaffoldBackgroundColor.withValues(alpha: 0),
              ],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  _StatusRow(state: s),
                  if (s.ghost != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    GhostCard(ghost: s.ghost!),
                  ],
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(
                      paused
                          ? 'PAUSED'
                          : s.autoPaused
                          ? 'AUTO-PAUSED'
                          : 'MOVING TIME',
                      key: ValueKey('$paused${s.autoPaused}'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: paused || s.autoPaused
                            ? AppColors.warning
                            : muted,
                      ),
                    ),
                  ),
                  Semantics(
                    label:
                        'Moving time ${Fmt.duration(s.movingTime.inMilliseconds)}',
                    excludeSemantics: true,
                    child: FittedBox(
                      child: Text(
                        Fmt.duration(s.movingTime.inMilliseconds),
                        style: theme.textTheme.displayLarge?.copyWith(
                          fontSize: 96,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Row(
                    children: [
                      Expanded(
                        child: _BigStat(
                          label: 'Distance',
                          value: Fmt.km(s.distanceM),
                          unit: 'km',
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 56,
                        color: theme.colorScheme.outline,
                      ),
                      Expanded(
                        child: _BigStat(
                          label: 'Pace',
                          value: Fmt.pace(s.currentPace),
                          unit: '/km',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (s.recovery != null)
                    RecoveryLivePanel(
                      recovery: s.recovery!,
                      onCancel: controller.cancelRecovery,
                    )
                  else
                    _HeartRate(state: s),
                  if (s.hasSensor &&
                      (s.targetZone != null || s.currentZone != null)) ...[
                    const SizedBox(height: AppSpacing.lg),
                    ZoneBar(
                      currentZone: s.currentZone,
                      targetZone: s.targetZone,
                      status: s.zoneStatus,
                      zones: s.zones,
                    ),
                  ],
                  const Spacer(),
                  if (s.hasSensor && s.recovery == null && !paused)
                    RecoveryTestButton(controller: controller),
                  _Controls(controller: controller, paused: paused),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BigStat extends StatelessWidget {
  const _BigStat({required this.label, required this.value, this.unit});
  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$label $value ${unit ?? ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: value, style: theme.textTheme.displayMedium),
                  if (unit != null)
                    TextSpan(
                      text: ' $unit',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Quiet status line: a coloured dot per signal, words only when something
/// needs attention.
class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.state});
  final LiveRunState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final ok = theme.colorScheme.primary;
    final (gpsLabel, gpsColor) = switch (state.gps) {
      GpsQuality.searching => ('Searching for GPS', AppColors.warning),
      GpsQuality.good => ('GPS', ok),
      GpsQuality.weak => ('Weak GPS', AppColors.warning),
      GpsQuality.lost => ('GPS lost', AppColors.danger),
    };
    final (hrLabel, hrColor) = !state.hasSensor
        ? ('No sensor', muted)
        : switch (state.sensor.status) {
            SensorStatus.connected => (state.sensor.deviceName ?? 'Sensor', ok),
            SensorStatus.connecting => ('Connecting', AppColors.warning),
            SensorStatus.reconnecting => ('Reconnecting', AppColors.warning),
            SensorStatus.failed => ('Sensor problem', AppColors.danger),
            SensorStatus.idle => ('Sensor off', muted),
          };
    Widget item(String label, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
      ],
    );
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      alignment: WrapAlignment.center,
      children: [item(gpsLabel, gpsColor), item(hrLabel, hrColor)],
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
    final live = !state.hrStale && state.hrBpm != null;
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PulsingHeart(bpm: live ? state.hrBpm : null, size: 36),
            const SizedBox(width: AppSpacing.sm),
            Text(
              live ? '${state.hrBpm}' : '--',
              style: theme.textTheme.displayMedium,
            ),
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
    final theme = Theme.of(context);
    return Row(
      children: [
        Semantics(
          button: true,
          label: paused ? 'Resume' : 'Pause',
          child: Material(
            color: paused
                ? AppColors.volt
                : theme.colorScheme.surfaceContainerHigh,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: paused ? controller.resume : controller.pause,
              child: SizedBox.square(
                dimension: 64,
                child: Icon(
                  paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  size: 32,
                  color: paused
                      ? AppColors.onVolt
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: HoldToConfirmButton(
            label: 'Hold to finish',
            icon: Icons.stop_rounded,
            onConfirmed: controller.stop,
          ),
        ),
      ],
    );
  }
}
