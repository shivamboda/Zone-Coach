import 'package:flutter/material.dart';

import '../../../core/utils/activity.dart';
import '../../../core/database/tables.dart';
import '../../../core/design_system/components.dart';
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
import 'widgets/zone_change_sheet.dart';

/// The in-run screen: huge glanceable numbers, honest sensor status, and
/// controls that are hard to trigger by accident.
class LiveRunView extends StatelessWidget {
  const LiveRunView({required this.controller, this.finishKey, super.key});

  final RunSessionController controller;

  /// On "Hold to finish", so the summary can grow out of it.
  final Key? finishKey;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<LiveRunState>(
      valueListenable: controller.state,
      builder: (context, s, _) {
        final theme = Theme.of(context);
        final paused = s.phase == RunPhase.paused;
        // Glow follows the heart-rate zone colour when known — the whole
        // screen tells you your effort at a glance.
        final glow = paused || s.autoPaused
            ? AppColors.warning
            : (s.currentZone != null && s.currentZone! > 0
                  ? AppPalette.of(context).zone(s.currentZone!)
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
                    const SizedBox(height: AppSpacing.md),
                    GhostCard(ghost: s.ghost!),
                  ],
                  const Spacer(),
                  if (paused || s.autoPaused) ...[
                    StatusBadge(
                      label: paused ? 'PAUSED' : 'AUTO-PAUSED',
                      color: AppColors.warning,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  // Hero: heart rate when there is a sensor (this is a zone
                  // coach), otherwise moving time.
                  if (s.recovery != null)
                    RecoveryLivePanel(
                      recovery: s.recovery!,
                      onCancel: controller.cancelRecovery,
                      walking: s.machine?.isRunning ?? true,
                    )
                  else if (s.hasSensor)
                    _HeartRate(state: s)
                  else
                    _Hero(
                      value: Fmt.duration(s.movingTime.inMilliseconds),
                      caption: 'moving time',
                    ),
                  if (s.hasSensor &&
                      s.recovery == null &&
                      (s.targetZone != null ||
                          s.currentZone != null ||
                          s.zones != null)) ...[
                    const SizedBox(height: AppSpacing.xl),
                    // Hold (not tap) to change the zone: safe in a pocket.
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPress: controller.canChangeZone
                          ? () => showZoneChangeSheet(context, controller)
                          : null,
                      child: Column(
                        children: [
                          ZoneBar(
                            currentZone: s.currentZone,
                            targetZone: s.targetZone,
                            status: s.zoneStatus,
                            zones: s.zones,
                            bpm: s.hrStale ? null : s.hrBpm,
                          ),
                          if (s.zones != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              s.targetZone == null
                                  ? 'Coach off · hold to change'
                                  : 'Hold to change zone',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (s.hasSensor || !s.indoor) ...[
                    const SizedBox(height: AppSpacing.xl * 1.5),
                    Row(
                      children: [
                        if (s.hasSensor)
                          Expanded(
                            child: _Stat(
                              label: 'Time',
                              value: Fmt.duration(s.movingTime.inMilliseconds),
                            ),
                          ),
                        if (!s.indoor) ...[
                          Expanded(
                            child: _Stat(
                              label: 'Distance',
                              value: Fmt.km(s.distanceM),
                              unit: 'km',
                            ),
                          ),
                          Expanded(
                            child: _Stat(
                              label: 'Pace',
                              value: Fmt.pace(s.currentPace),
                              unit: '/km',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const Spacer(),
                  const SizedBox(height: AppSpacing.sm),
                  _Controls(
                    controller: controller,
                    paused: paused,
                    finishKey: finishKey,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The one big number in the middle of the screen.
class _Hero extends StatelessWidget {
  const _Hero({required this.value, required this.caption, this.leading});
  final String value;
  final String caption;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$value $caption',
      excludeSemantics: true,
      child: Column(
        children: [
          FittedBox(
            child: Text(
              value,
              style: theme.textTheme.displayLarge?.copyWith(
                fontSize: 120,
                height: 1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 6)],
              Text(
                caption,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Secondary stat: small caps label over a medium number.
class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.unit});
  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      label: '$label $value ${unit ?? ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (unit != null)
                    TextSpan(
                      text: ' $unit',
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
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
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
      ],
    );
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.sm,
      alignment: WrapAlignment.center,
      children: [
        if (state.indoor)
          item((state.machine ?? IndoorMachine.treadmill).label, muted)
        else
          item(gpsLabel, gpsColor),
        item(hrLabel, hrColor),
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
    final live = !state.hrStale && state.hrBpm != null;
    // Only speak up when the number is not plain live sensor data.
    final trusted = live && state.hrSource == HrSourceKind.ble;
    return Column(
      children: [
        _Hero(
          value: live ? '${state.hrBpm}' : '--',
          caption: 'bpm',
          leading: PulsingHeart(bpm: live ? state.hrBpm : null, size: 18),
        ),
        if (!trusted) ...[
          const SizedBox(height: AppSpacing.sm),
          HrSourceBadge(source: state.hrSource, stale: state.hrStale),
        ],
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
  const _Controls({
    required this.controller,
    required this.paused,
    this.finishKey,
  });
  final RunSessionController controller;
  final bool paused;
  final Key? finishKey;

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
            key: finishKey,
            label: 'Hold to finish',
            icon: Icons.stop_rounded,
            onConfirmed: controller.stop,
          ),
        ),
      ],
    );
  }
}
