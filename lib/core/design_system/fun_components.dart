import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// Seven-day bar chart (Mon → Sun) with two series side by side on one
/// scale: running (accent) and cardio machines. Days with nothing show a
/// short stub so the week's shape is always visible. Tap a day to read its
/// numbers below the bars (today is selected to start with).
class WeekBars extends StatefulWidget {
  const WeekBars({
    required this.values,
    required this.todayIndex,
    this.machine,
    super.key,
  });

  /// Running km per day (metres), Monday first.
  final List<double> values;

  /// Machine km per day (metres), Monday first. Null: running only.
  final List<double>? machine;
  final int todayIndex;

  @override
  State<WeekBars> createState() => _WeekBarsState();
}

class _WeekBarsState extends State<WeekBars> {
  static const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _barMax = 72.0;

  late int _selected = widget.todayIndex;

  static String _km(double m) => (m / 1000).toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final run = widget.values;
    final mach = widget.machine;
    final runColor = theme.colorScheme.primary;
    final machColor = theme.brightness == Brightness.dark
        ? AppColors.machineDark
        : AppColors.machineLight;
    final maxV = [...run, ...?mach].fold<double>(0, math.max);

    Widget bar(double v, Color c, int i) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: maxV == 0 ? 0 : v / maxV),
      duration: Duration(milliseconds: 500 + i * 60),
      curve: Curves.easeOutCubic,
      builder: (_, f, _) => Container(
        width: 9,
        height: math.max(4, _barMax * f),
        decoration: BoxDecoration(
          color: c,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    );

    final sel = _selected;
    final parts = [
      if (run[sel] > 0) 'Running ${_km(run[sel])} km',
      if ((mach?[sel] ?? 0) > 0) 'Machines ${_km(mach![sel])} km',
    ];
    final readout = [
      _dayNames[sel],
      if (parts.isEmpty) 'No sessions' else ...parts,
    ].join('  ·  ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: _barMax + 32,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == sel,
                    label:
                        '${_dayNames[i]}: running ${_km(run[i])} km'
                        '${mach == null ? '' : ', machines ${_km(mach[i])} km'}',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selected = i);
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (run[i] == 0 && (mach?[i] ?? 0) == 0)
                                // Nothing that day: one quiet stub.
                                Container(
                                  width: 20,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color:
                                        theme.colorScheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                )
                              else ...[
                                bar(
                                  run[i],
                                  run[i] > 0
                                      ? runColor
                                      : theme.colorScheme.surfaceContainerHigh,
                                  i,
                                ),
                                if (mach != null) ...[
                                  const SizedBox(width: 2),
                                  bar(
                                    mach[i],
                                    mach[i] > 0
                                        ? machColor
                                        : theme
                                              .colorScheme
                                              .surfaceContainerHigh,
                                    i,
                                  ),
                                ],
                              ],
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: i == sel
                                  ? theme.colorScheme.surfaceContainerHigh
                                  : Colors.transparent,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              _days[i],
                              style: theme.textTheme.labelMedium?.copyWith(
                                letterSpacing: 0,
                                fontWeight: i == widget.todayIndex
                                    ? FontWeight.w800
                                    : null,
                                color: i == sel || i == widget.todayIndex
                                    ? theme.colorScheme.onSurface
                                    : muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        ExcludeSemantics(
          child: Text(
            readout,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ],
    );
  }
}

/// A heart that beats at the measured heart rate — a small touch that makes
/// the live number feel alive. Stops when the reading is stale.
class PulsingHeart extends StatefulWidget {
  const PulsingHeart({required this.bpm, this.size = 32, super.key});

  final int? bpm;
  final double size;

  @override
  State<PulsingHeart> createState() => _PulsingHeartState();
}

class _PulsingHeartState extends State<PulsingHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PulsingHeart old) {
    super.didUpdateWidget(old);
    if (old.bpm != widget.bpm) _sync();
  }

  void _sync() {
    final bpm = widget.bpm;
    if (bpm == null || bpm <= 0) {
      _c.stop();
      _c.value = 0;
      return;
    }
    _c.duration = Duration(milliseconds: (60000 / bpm).round());
    if (!_c.isAnimating) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        // Quick "lub-dub" in the first third of each beat.
        final t = _c.value;
        final s = t < 0.15
            ? 1 + 0.18 * math.sin(t / 0.15 * math.pi)
            : t < 0.3
            ? 1 + 0.08 * math.sin((t - 0.15) / 0.15 * math.pi)
            : 1.0;
        return Transform.scale(scale: s, child: child);
      },
      child: Icon(
        Icons.favorite_rounded,
        color: widget.bpm == null
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : AppColors.danger,
        size: widget.size,
      ),
    );
  }
}

/// Press-and-hold to confirm — prevents ending a run by an accidental tap in
/// a pocket. Fills up over [holdDuration], with haptic feedback.
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    required this.label,
    required this.icon,
    required this.onConfirmed,
    this.color = AppColors.danger,
    this.holdDuration = const Duration(milliseconds: 1200),
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onConfirmed;
  final Color color;
  final Duration holdDuration;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.holdDuration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) {
            HapticFeedback.heavyImpact();
            widget.onConfirmed();
            _c.value = 0;
          }
        });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '${widget.label}. Press and hold.',
      onTap: widget.onConfirmed,
      child: GestureDetector(
        onTapDown: (_) {
          HapticFeedback.selectionClick();
          _c.forward();
        },
        onTapUp: (_) => _c.reverse(),
        onTapCancel: () => _c.reverse(),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.button),
            child: Container(
              height: 60,
              color: widget.color.withValues(alpha: 0.18),
              child: Stack(
                children: [
                  FractionallySizedBox(
                    widthFactor: _c.value,
                    child: Container(color: widget.color),
                  ),
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, color: _fg(theme)),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          _c.value > 0 ? 'Keep holding…' : widget.label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: _fg(theme),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _fg(ThemeData theme) => _c.value > 0.5 ? Colors.white : widget.color;
}

/// The big round Start button, with a slow "breathing" halo inviting a tap.
class StartButton extends StatefulWidget {
  const StartButton({required this.onPressed, this.busy = false, super.key});

  final VoidCallback? onPressed;
  final bool busy;

  @override
  State<StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends State<StartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A few gentle breaths, then rest (saves battery). None if the user
    // asked the OS to reduce motion.
    if (!MediaQuery.of(context).disableAnimations && !_c.isAnimating) {
      _c.repeat(reverse: true, count: 6);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const size = 168.0;
    return Semantics(
      button: true,
      label: 'Start run',
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = Curves.easeInOut.transform(_c.value);
          return Container(
            width: size + 40,
            height: size + 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.volt.withValues(alpha: 0.06 + 0.10 * t),
            ),
            child: child,
          );
        },
        child: Material(
          color: AppColors.volt,
          shape: const CircleBorder(),
          elevation: 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.busy ? null : widget.onPressed,
            child: SizedBox(
              width: size,
              height: size,
              child: Center(
                child: widget.busy
                    ? const CircularProgressIndicator(color: AppColors.onVolt)
                    : Text(
                        'START',
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: AppColors.onVolt,
                          letterSpacing: 2,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded square with a tinted icon — gives lists a friendly rhythm.
class IconTile extends StatelessWidget {
  const IconTile({required this.icon, this.color, super.key});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: c),
    );
  }
}
